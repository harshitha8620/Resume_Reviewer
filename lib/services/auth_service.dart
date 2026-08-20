import 'package:amplify_auth_cognito/amplify_auth_cognito.dart';
import 'package:amplify_flutter/amplify_flutter.dart';

import '../app_config.dart';

class AuthService {
  static Future<void> configure() async {
    if (Amplify.isConfigured) return;
    await Amplify.addPlugin(AmplifyAuthCognito());
    await Amplify.configure(amplifyConfig());
  }

  static Future<bool> isSignedIn() async {
    final session = await Amplify.Auth.fetchAuthSession();
    return session.isSignedIn;
  }

  static Future<String> idToken() async {
    final session = await Amplify.Auth.fetchAuthSession()
        as CognitoAuthSession;
    return session.userPoolTokensResult.value.idToken.raw;
  }

  static Future<SignUpResult> signUp(
    String email,
    String password, {
    String? fullName,
    String? phone,
  }) {
    final attrs = <AuthUserAttributeKey, String>{
      AuthUserAttributeKey.email: email,
    };
    if (fullName != null && fullName.trim().isNotEmpty) {
      attrs[AuthUserAttributeKey.name] = fullName.trim();
    }
    if (phone != null && phone.trim().isNotEmpty) {
      attrs[AuthUserAttributeKey.phoneNumber] = phone.trim();
    }
    return Amplify.Auth.signUp(
      username: email,
      password: password,
      options: SignUpOptions(userAttributes: attrs),
    );
  }

  static Future<SignUpResult> confirmSignUp(String email, String code) {
    return Amplify.Auth.confirmSignUp(
        username: email, confirmationCode: code);
  }

  static Future<SignInResult> signIn(String email, String password) {
    return Amplify.Auth.signIn(username: email, password: password);
  }


  static Future<void> updateProfile(
      {String? fullName, String? phone}) async {
    final attrs = <AuthUserAttribute>[];
    if (fullName != null && fullName.trim().isNotEmpty) {
      attrs.add(AuthUserAttribute(
          userAttributeKey: AuthUserAttributeKey.name,
          value: fullName.trim()));
    }
    if (phone != null && phone.trim().isNotEmpty) {
      attrs.add(AuthUserAttribute(
          userAttributeKey: AuthUserAttributeKey.phoneNumber,
          value: phone.trim()));
    }
    if (attrs.isNotEmpty) {
      await Amplify.Auth.updateUserAttributes(attributes: attrs);
    }
  }

  static Future<void> signOut() => Amplify.Auth.signOut();

  static Future<void> resendCode(String email) =>
      Amplify.Auth.resendSignUpCode(username: email);
}
