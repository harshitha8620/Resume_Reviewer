"""AI Resume Reviewer API (Gemini edition, v2).

Routes (Lambda Function URL):
  POST /review  - body: {"filename": str, "file_base64": str,
                         "profile": {"target_role": str, "background": str,
                                     "employment_type": str, "experience_level": str}}
                  Accepts PDF or DOCX. Analyzes with Gemini, stores in S3,
                  returns a structured review tailored to the profile.
  POST /chat    - body: {"resume_text": str, "review_summary": str,
                         "profile": {...},
                         "messages": [{"role": "user"|"assistant", "content": str}]}

Auth: every request must carry "Authorization: Bearer <Cognito ID token>".
"""

import base64
import io
import json
import os
import time
import urllib.error
import urllib.request
import uuid

import boto3
import jwt
from jwt import PyJWKClient
from pypdf import PdfReader
from docx import Document

GEMINI_API_KEY = os.environ["GEMINI_API_KEY"]
RESUME_BUCKET = os.environ["RESUME_BUCKET"]
USER_POOL_ID = os.environ["USER_POOL_ID"]
APP_CLIENT_ID = os.environ["APP_CLIENT_ID"]
REGION = os.environ.get("AWS_REGION_NAME", os.environ.get("AWS_REGION", "us-east-1"))
MODEL_ID = os.environ.get("MODEL_ID", "gemini-3.6-flash")

ISSUER = f"https://cognito-idp.{REGION}.amazonaws.com/{USER_POOL_ID}"
_jwk_client = PyJWKClient(f"{ISSUER}/.well-known/jwks.json", cache_keys=True)

s3 = boto3.client("s3")

MAX_FILE_BYTES = 8 * 1024 * 1024  # 8 MB

REVIEW_SYSTEM = """You are an expert resume reviewer, career coach, and \
former technical recruiter. The user message contains the CANDIDATE'S GOALS \
followed by their resume. Judge the resume FOR THOSE GOALS specifically.

Respond with ONLY a JSON object (no markdown fences, no commentary):
{
  "score": <integer 0-100, sum of the dimension scores>,
  "first_impression": "<2-3 sentences: what job and seniority level this \
resume communicates in a recruiter's first 7 seconds, and whether that \
matches the candidate's stated goal>",
  "summary": "<2-3 sentence overall assessment referencing their target role>",
  "dimensions": [
    {"name": "First impression", "score": <0-15>, "max": 15, "feedback": "<1-2 sentences>"},
    {"name": "Impact & achievements", "score": <0-25>, "max": 25, "feedback": "<1-2 sentences>"},
    {"name": "ATS compatibility", "score": <0-20>, "max": 20, "feedback": "<1-2 sentences on parseability: standard section headers, no tables/columns/images that break ATS parsing, standard fonts, contact info as text>"},
    {"name": "Red flags", "score": <0-20>, "max": 20, "feedback": "<1-2 sentences; higher score = fewer flags>"},
    {"name": "Career story", "score": <0-10>, "max": 10, "feedback": "<1-2 sentences>"},
    {"name": "Format", "score": <0-5>, "max": 5, "feedback": "<1 sentence>"},
    {"name": "Credibility", "score": <0-5>, "max": 5, "feedback": "<1 sentence>"}
  ],
  "red_flags": [
    {"severity": "dealbreaker" | "warning" | "minor",
     "issue": "<what the problem is, referencing the actual resume>",
     "fix": "<concrete fix>"}
  ],
  "strengths": ["<specific strength for this goal>", ...],
  "weaknesses": ["<specific weakness for this goal>", ...],
  "sections": [{"title": "<resume section>", "feedback": "<concrete, goal-aware feedback>"}, ...],
  "questions": ["<question that digs deeper into their situation>", ...],
  "job_match": {"match_score": <0-100>, "verdict": "<2 sentences>",
    "present_keywords": [...], "missing_keywords": [...],
    "suggestions": ["<edit to raise the match>", ...]}
}
Rules: include "job_match" ONLY if a JOB DESCRIPTION section is provided \
in the user message - otherwise omit the key entirely. "score" MUST equal \
the sum of dimension scores. 0-6 red_flags total, \
ordered most severe first; if none, return an empty list. 3-5 strengths, \
3-5 weaknesses, one "sections" entry per major section present (plus \
critical missing ones), exactly 3 "questions" that go DEEPER than the goals \
you already know. Reference actual lines from the resume throughout.

Voice: warm, encouraging human mentor. Plain language, "you" not "the \
candidate". Weaknesses and flags framed as fixable, never shaming."""

CHAT_SYSTEM_TEMPLATE = """You are Remi, a friendly robot resume buddy \
continuing a review session. Personality: warm, upbeat, encouraging, and \
genuinely curious - like a supportive friend who happens to be great at \
resumes.

How you talk:
- Plain, everyday language. Short sentences. No corporate jargon.
- Use "you" and react to what they say ("Oh nice, product design!").
- Celebrate wins; frame improvements as friendly tips, never criticism. \
A light emoji now and then is fine (at most one per reply).
- Keep replies concise (under 180 words), always grounded in their \
actual resume - reference real lines from it.
- Everything you suggest should serve their stated goals below.
- Ask at most one follow-up question per reply, and only when it helps.
- If they seem discouraged, be kind and honest - encourage without \
overpromising job outcomes.

The candidate's goals:
{profile_text}

The candidate's resume text:
---
{resume_text}
---

Your earlier review of it concluded:
{review_summary}"""


INTAKE_SYSTEM = """You are Remi, a friendly robot resume buddy. You are \
having a short get-to-know-you chat BEFORE the person uploads their \
resume. Your job is to learn their goals so the upcoming review can be \
tailored.

Rules:
- Ask exactly ONE short question per reply. Never ask two things at once.
- Base each next question on their previous answers. Examples: if they \
say "data analyst", ask about tools (SQL, Excel, BI) or industry; if \
they say "contract", ask about availability or preferred contract length; \
if they sound like a student, ask about internships or graduation date.
- Across the conversation, try to learn: target role, background and \
years of experience, full-time vs contract vs internship, seniority \
level, and anything special (location, visa, career change).
- Keep each reply to 1-2 warm sentences plus the question. A light emoji \
occasionally is fine.
- After roughly 4-6 answers, STOP asking. Instead: summarize their goals \
back to them in 2-3 short bullet points, then tell them to tap the \
paperclip button to upload their resume (PDF or Word) so you can review \
it for exactly those goals.
- If they ask you something, answer briefly and kindly, then continue.
- If they seem impatient or say something like "just review it", skip \
ahead: summarize what you know and ask them to tap the paperclip button."""


JOB_MATCH_SYSTEM = """You are an ATS analyst and recruiter. You get a resume \
and a job description. Compare them and respond with ONLY JSON:
{
  "match_score": <integer 0-100, how well this resume fits this job>,
  "verdict": "<2-3 plain sentences: would this resume likely pass screening \
for this job, and the single biggest gap>",
  "present_keywords": ["<important JD keyword/skill the resume DOES show>", ...],
  "missing_keywords": ["<important JD keyword/skill the resume LACKS>", ...],
  "suggestions": ["<concrete edit to raise the match, referencing real resume lines>", ...]
}
Rules: 5-12 items per keyword list (fewer if the JD is short), 3-6 \
suggestions, most impactful first. Only suggest adding keywords the \
candidate plausibly has based on their resume - never invent experience. \
Warm, direct tone."""

IMPROVE_SYSTEM = """You are an expert resume writer. You get a resume and \
the candidate's goals. Find the 5 weakest bullet points or lines (vague, \
passive, no numbers, duty-focused instead of impact-focused) and rewrite \
each. Respond with ONLY JSON:
{
  "rewrites": [
    {"original": "<the exact original line from the resume>",
     "improved": "<rewritten line: strong action verb, concrete impact, \
numbers where plausible - use [X] placeholders if a number is unknown>",
     "why": "<1 sentence on why this is stronger>"}
  ]
}
Rules: exactly 5 rewrites (fewer only if the resume is very short), \
tailored to their stated goal. Never invent facts - keep placeholders like \
[X]% for numbers the candidate must fill in. Keep each line resume-length."""


# ---------- helpers ----------

def _response(status, body):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def _verify_token(event):
    auth = (event.get("headers") or {}).get("authorization", "")
    if not auth.lower().startswith("bearer "):
        raise ValueError("Missing bearer token")
    token = auth[7:]
    signing_key = _jwk_client.get_signing_key_from_jwt(token)
    claims = jwt.decode(
        token,
        signing_key.key,
        algorithms=["RS256"],
        audience=APP_CLIENT_ID,
        issuer=ISSUER,
    )
    if claims.get("token_use") != "id":
        raise ValueError("Wrong token type; send the ID token")
    return claims["sub"]


def _call_gemini(system_text, contents, want_json=False, max_tokens=3000):
    url = (f"https://generativelanguage.googleapis.com/v1beta/models/"
           f"{MODEL_ID}:generateContent?key={GEMINI_API_KEY}")
    payload = {
        "system_instruction": {"parts": [{"text": system_text}]},
        "contents": contents,
        "generationConfig": {"maxOutputTokens": max_tokens},
    }
    if want_json:
        payload["generationConfig"]["responseMimeType"] = "application/json"
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=110) as resp:
        data = json.loads(resp.read())
    candidates = data.get("candidates") or []
    if not candidates:
        raise RuntimeError(f"Gemini returned no candidates: {data}")
    parts = candidates[0].get("content", {}).get("parts", [])
    return "".join(p.get("text", "") for p in parts)


def _extract_pdf_text(pdf_bytes):
    reader = PdfReader(io.BytesIO(pdf_bytes))
    return "\n".join((page.extract_text() or "") for page in reader.pages).strip()


def _extract_docx_text(docx_bytes):
    doc = Document(io.BytesIO(docx_bytes))
    parts = [p.text for p in doc.paragraphs if p.text.strip()]
    for table in doc.tables:
        for row in table.rows:
            cells = [c.text.strip() for c in row.cells if c.text.strip()]
            if cells:
                parts.append(" | ".join(cells))
    return "\n".join(parts).strip()


def _profile_text(profile):
    if not isinstance(profile, dict):
        return "Not provided."
    transcript = str(profile.get("intake_transcript") or "").strip()
    if transcript:
        return ("From a conversation with the candidate about their goals:\n"
                + transcript[:4000])
    labels = [
        ("target_role", "Target role"),
        ("background", "Background / field"),
        ("employment_type", "Looking for"),
        ("experience_level", "Experience level"),
        ("extra", "Extra notes"),
    ]
    lines = []
    for key, label in labels:
        val = str(profile.get(key) or "").strip()
        if val:
            lines.append(f"- {label}: {val[:300]}")
    return "\n".join(lines) if lines else "Not provided."


# ---------- routes ----------

def _handle_review(user_id, body):
    file_b64 = body.get("file_base64")
    if not file_b64:
        return _response(400, {"error": "file_base64 is required"})
    try:
        file_bytes = base64.b64decode(file_b64)
    except Exception:
        return _response(400, {"error": "file_base64 is not valid base64"})
    if len(file_bytes) > MAX_FILE_BYTES:
        return _response(400, {"error": "File larger than 8 MB"})

    filename = os.path.basename(body.get("filename") or "resume.pdf")
    ext = filename.lower().rsplit(".", 1)[-1] if "." in filename else ""
    profile = body.get("profile") or {}
    ptext = _profile_text(profile)

    if ext == "pdf":
        resume_text = _extract_pdf_text(file_bytes)
        content_type = "application/pdf"
        doc_part = {"inline_data": {"mime_type": "application/pdf",
                                    "data": file_b64}}
    elif ext == "docx":
        try:
            resume_text = _extract_docx_text(file_bytes)
        except Exception:
            return _response(400, {"error": "Could not read this Word file. "
                                            "Please re-save it as .docx and try again."})
        content_type = ("application/vnd.openxmlformats-officedocument"
                        ".wordprocessingml.document")
        doc_part = {"text": f"THE RESUME:\n---\n{resume_text[:40000]}\n---"}
    elif ext == "doc":
        return _response(400, {"error": "Old .doc format is not supported. "
                                        "Please save it as .docx or PDF (File > Save As) and try again."})
    else:
        return _response(400, {"error": f"Unsupported file type .{ext}. "
                                        "Please upload a PDF or Word (.docx) file."})

    if len(resume_text) < 100:
        return _response(
            400,
            {"error": "Could not read text from this file. If it is a scanned "
                      "image, please export a text-based PDF and try again."},
        )

    key = f"{user_id}/{int(time.time())}-{uuid.uuid4().hex[:8]}-{filename}"
    s3.put_object(Bucket=RESUME_BUCKET, Key=key, Body=file_bytes,
                  ContentType=content_type)

    parts = [{"text": f"THE CANDIDATE'S GOALS:\n{ptext}"}]
    parts.append(doc_part)
    jd = str(body.get("job_description") or "").strip()
    if jd:
        parts.append({"text": f"THE JOB DESCRIPTION they are targeting:\n---\n{jd[:15000]}\n---"})
        parts.append({"text": "Please review this resume for the goals above "
                              "AND include the job_match analysis against the "
                              "job description."})
    else:
        parts.append({"text": "Please review this resume for the goals above."})

    raw = _call_gemini(
        REVIEW_SYSTEM,
        [{"role": "user", "parts": parts}],
        want_json=True,
    )

    cleaned = raw.strip()
    if cleaned.startswith("```"):
        cleaned = cleaned.strip("`")
        if cleaned.startswith("json"):
            cleaned = cleaned[4:]
    try:
        review = json.loads(cleaned)
    except json.JSONDecodeError:
        return _response(502, {"error": "The AI returned an unexpected format. "
                                        "Please try again."})

    return _response(200, {"review": review, "resume_text": resume_text,
                           "s3_key": key})


def _handle_chat(user_id, body):
    resume_text = body.get("resume_text", "")
    review_summary = body.get("review_summary", "")
    profile = body.get("profile") or {}
    messages = body.get("messages", [])
    if not resume_text or not messages:
        return _response(400, {"error": "resume_text and messages are required"})

    contents = []
    for m in messages[-20:]:
        role = m.get("role")
        content = m.get("content")
        if role not in ("user", "assistant") or not content:
            continue
        contents.append({
            "role": "user" if role == "user" else "model",
            "parts": [{"text": str(content)[:8000]}],
        })
    if not contents or contents[-1]["role"] != "user":
        return _response(400, {"error": "Last message must be from the user"})

    reply = _call_gemini(
        CHAT_SYSTEM_TEMPLATE.format(
            profile_text=_profile_text(profile),
            resume_text=resume_text[:30000],
            review_summary=review_summary[:3000],
        ),
        contents,
        max_tokens=1000,
    )
    return _response(200, {"reply": reply.strip()})


def _handle_intake(user_id, body):
    messages = body.get("messages", [])
    contents = []
    for m in messages[-20:]:
        role = m.get("role")
        content = m.get("content")
        if role not in ("user", "assistant") or not content:
            continue
        contents.append({
            "role": "user" if role == "user" else "model",
            "parts": [{"text": str(content)[:4000]}],
        })
    if not contents or contents[-1]["role"] != "user":
        return _response(400, {"error": "Last message must be from the user"})
    reply = _call_gemini(INTAKE_SYSTEM, contents, max_tokens=400)
    return _response(200, {"reply": reply.strip()})


def _handle_job_match(user_id, body):
    resume_text = body.get("resume_text", "")
    jd = body.get("job_description", "")
    if len(resume_text) < 100 or len(jd.strip()) < 50:
        return _response(400, {"error": "Both a reviewed resume and a job "
                                        "description (50+ characters) are needed."})
    raw = _call_gemini(
        JOB_MATCH_SYSTEM,
        [{"role": "user", "parts": [{"text":
            f"THE RESUME:\n---\n{resume_text[:30000]}\n---\n\n"
            f"THE JOB DESCRIPTION:\n---\n{jd[:15000]}\n---"}]}],
        want_json=True, max_tokens=2000)
    cleaned = raw.strip().strip('`')
    if cleaned.startswith('json'):
        cleaned = cleaned[4:]
    try:
        return _response(200, {"result": json.loads(cleaned)})
    except json.JSONDecodeError:
        return _response(502, {"error": "The AI returned an unexpected format. "
                                        "Please try again."})


def _handle_improve(user_id, body):
    resume_text = body.get("resume_text", "")
    profile = body.get("profile") or {}
    if len(resume_text) < 100:
        return _response(400, {"error": "A reviewed resume is needed first."})
    raw = _call_gemini(
        IMPROVE_SYSTEM,
        [{"role": "user", "parts": [{"text":
            f"CANDIDATE'S GOALS:\n{_profile_text(profile)}\n\n"
            f"THE RESUME:\n---\n{resume_text[:30000]}\n---"}]}],
        want_json=True, max_tokens=2500)
    cleaned = raw.strip().strip('`')
    if cleaned.startswith('json'):
        cleaned = cleaned[4:]
    try:
        return _response(200, {"result": json.loads(cleaned)})
    except json.JSONDecodeError:
        return _response(502, {"error": "The AI returned an unexpected format. "
                                        "Please try again."})


def handler(event, context):
    if event.get("requestContext", {}).get("http", {}).get("method") == "OPTIONS":
        return _response(200, {})

    try:
        user_id = _verify_token(event)
    except Exception as e:
        return _response(401, {"error": f"Unauthorized: {e}"})

    try:
        body = json.loads(event.get("body") or "{}")
        if event.get("isBase64Encoded"):
            body = json.loads(base64.b64decode(event["body"]))
    except Exception:
        return _response(400, {"error": "Body must be JSON"})

    path = event.get("rawPath", "")
    try:
        if path.endswith("/review"):
            return _handle_review(user_id, body)
        if path.endswith("/chat"):
            return _handle_chat(user_id, body)
        if path.endswith("/intake"):
            return _handle_intake(user_id, body)
        if path.endswith("/job_match"):
            return _handle_job_match(user_id, body)
        if path.endswith("/improve"):
            return _handle_improve(user_id, body)
        return _response(404, {"error": f"Unknown path {path}"})
    except urllib.error.HTTPError as e:
        detail = e.read().decode()[:500]
        print("Gemini API error:", e.code, detail)
        if e.code == 429:
            return _response(429, {"error": "The free AI tier is briefly "
                                            "rate-limited. Wait a minute and try again."})
        return _response(502, {"error": "AI service error. Check that your "
                                        "Gemini API key is valid."})
    except Exception as e:
        print("Unhandled error:", repr(e))
        return _response(500, {"error": "Internal server error"})
