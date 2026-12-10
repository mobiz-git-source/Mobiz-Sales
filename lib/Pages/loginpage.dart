import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobizapp/Pages/store/StorePage.dart';
import 'package:mobizapp/Utilities/app_access.dart';
import 'package:mobizapp/confg/appconfig.dart';
import 'package:mobizapp/DashBoardScreen.dart';

import '../Components/commonwidgets.dart';
import '../Models/LoginModelClass.dart';
import '../Utilities/rest_ds.dart';
import '../Utilities/sharepref.dart';
import '../Utilities/auth_client.dart';
import '../Utilities/login_memory.dart';
import '../confg/sizeconfig.dart';
import '../Models/appstate.dart';
import '../Pages/homepage.dart';
import '../Pages/error_handling_screen.dart';
import 'homepage_Driver.dart';

class LoginScreen extends StatefulWidget {
  static const routeName = "/LoginScreen";

  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final SharedPref sharedPref = SharedPref();
  final _passwordFocus = FocusNode();
  bool _obscurePassword = true;
  bool _remember = true;
  bool _busy = false;
  String? _error; // shown under the fields

  static const _ink = Color(0xFF1A1833);

  @override
  void initState() {
    super.initState();
    LoginMemory.read().then((r) {
      if (!mounted) return;
      final (remember, email) = r;
      setState(() {
        _remember = remember || email.isEmpty; // default on for a first login
        if (remember && email.isNotEmpty) _username.text = email;
      });
    });
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _username.text.trim();
    String? err;
    if (email.isEmpty) {
      err = 'Enter your email address.';
    } else if (!email.contains('@')) {
      err = 'Enter a valid email address.';
    } else if (_password.text.isEmpty) {
      err = 'Enter your password.';
    }
    setState(() => _error = err);
    if (err != null) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      _username.text = email;
      await _login();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20, color: const Color(0xFF5A4FF0)),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF4F5F9),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide:
                const BorderSide(color: AppConfig.colorPrimary, width: 1.6)),
      );

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    final mq = MediaQuery.of(context);
    final wide = mq.size.width >= 600;
    final topH = (mq.size.height * (wide ? 0.32 : 0.36)).clamp(220.0, 340.0).toDouble();

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // dark brand band behind the card
          Container(
            height: topH + mq.padding.top,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_ink, Color(0xFF3A3399)],   // ink to indigo (AppConfig.colorPrimary is ink now)
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // (2026-12-10) the logo sits on the dark band in white,
                          // without a tile behind it
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: ColorFiltered(
                              colorFilter: const ColorFilter.mode(
                                  Colors.white, BlendMode.srcIn),
                              child: Image.asset('Assets/Images/logo.png',
                                  fit: BoxFit.contain),
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Mobiz',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      height: 1.1)),
                              Text('Sales',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 15)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x1A1A1833),
                                blurRadius: 30,
                                offset: Offset(0, 12)),
                          ],
                        ),
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('Welcome back',
                                  style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: _ink)),
                              const SizedBox(height: 4),
                              Text('Sign in to continue',
                                  style: TextStyle(
                                      fontSize: 14, color: Colors.grey.shade600)),
                              const SizedBox(height: 22),
                              TextField(
                                controller: _username,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                autofillHints: const [
                                  AutofillHints.email,
                                  AutofillHints.username
                                ],
                                onSubmitted: (_) => _passwordFocus.requestFocus(),
                                decoration: _field(
                                    'Email', Icons.mail_outline_rounded),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: _password,
                                focusNode: _passwordFocus,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onSubmitted: (_) => _submit(),
                                decoration: _field(
                                  'Password',
                                  Icons.key_rounded,
                                  suffix: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 20,
                                    ),
                                    onPressed: () => setState(() =>
                                        _obscurePassword = !_obscurePassword),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () =>
                                    setState(() => _remember = !_remember),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: _remember,
                                      activeColor: AppConfig.colorPrimary,
                                      visualDensity: VisualDensity.compact,
                                      onChanged: (v) =>
                                          setState(() => _remember = v ?? false),
                                    ),
                                    const Text('Remember me'),
                                  ],
                                ),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: _error == null
                                    ? const SizedBox(height: 8)
                                    : Container(
                                        key: ValueKey(_error),
                                        margin: const EdgeInsets.only(
                                            top: 4, bottom: 10),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFDECEC),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.error_outline_rounded,
                                                color: Color(0xFFD23A40),
                                                size: 18),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(_error!,
                                                  style: const TextStyle(
                                                      color: Color(0xFFB4262C),
                                                      fontSize: 13)),
                                            ),
                                          ],
                                        ),
                                      ),
                              ),
                              SizedBox(
                                height: 52,
                                child: FilledButton(
                                  onPressed: _busy ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppConfig.colorPrimary,
                                    disabledBackgroundColor:
                                        AppConfig.colorPrimary.withOpacity(0.6),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: _busy
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: Colors.white))
                                      : const Text('Sign in',
                                          style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Text('Forgot your password? Ask your admin.',
                            style: TextStyle(
                                fontSize: 12.5, color: Colors.grey.shade600)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  OutlineInputBorder myinputborder() {
    return const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)),
      borderSide: BorderSide(
        color: Colors.grey,
        width: 3,
      ),
    );
  }

  OutlineInputBorder myfocusborder() {
    return const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)),
      borderSide: BorderSide(
        color: AppConfig.colorPrimary,
        width: 3,
      ),
    );
  }

  Future<String> getDeviceId() async {
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      var androidInfo = await deviceInfo.androidInfo;
      return androidInfo.id;
    } else {
      var iosInfo = await deviceInfo.iosInfo;
      return iosInfo.identifierForVendor ?? "";
    }
  }

  void printFullText(String text) {
    final pattern = RegExp('.{1,800}');
    pattern.allMatches(text).forEach((match) => print(match.group(0)));
  }
  Future<String> _getFcmTokenSafe() async {
    try {
      if (Platform.isIOS) {
        String? apns = await FirebaseMessaging.instance.getAPNSToken();
        int tries = 0;
        while (apns == null && tries < 5) {
          await Future.delayed(const Duration(seconds: 1));
          apns = await FirebaseMessaging.instance.getAPNSToken();
          tries++;
        }
        if (apns == null) {
          print("APNs token not available, continuing without FCM token");
          return "";
        }
      }
      return await FirebaseMessaging.instance.getToken() ?? "";
    } catch (e) {
      print("FCM token error (non-blocking): $e");
      return "";
    }
  }  String _apiMessage(dynamic res, String fallback) {
    try {
      if (res is Map) {
        final m = res['messages'];
        if (m is List && m.isNotEmpty) return m.first.toString();
        if (m is String && m.isNotEmpty) return m;
        for (final k in ['message', 'description', 'error']) {
          final v = res[k];
          if (v != null && v.toString().isNotEmpty) return v.toString();
        }
      }
    } catch (_) {}
    return fallback;
  }
  Future<void> _login() async {
    AppState appState = AppState();
    RestDatasource api = RestDatasource();

    try {
     
          final fcmToken = await _getFcmTokenSafe();
      print("FCM TOKEN LOGIN: $fcmToken");

   
      final deviceId = await getDeviceId();
      print("DEVICE ID LOGIN: $deviceId");

      Map<String, String> bodyJson = {
        "email": _username.text,
        "password": _password.text,
      "fcm_token": fcmToken ?? "",
        "device_id": deviceId,
      };

      dynamic resJson = await api.sendData(
        '/api/login',
        null,
        jsonEncode(bodyJson),
      );

      if (resJson == null || resJson.isEmpty) {
        if (mounted) {
          CommonWidgets.showDialogueBox(
              context: context,
              title: "Error",
              msg: "Server connection failed.");
        }
        return;
      }

      if (resJson['status_code'] == 401) {
        if (mounted) {
          CommonWidgets.showDialogueBox(
            context: context,
            title: "Login Failed",
            msg: _apiMessage(resJson, "Invalid email or password."),
          );
        }
        return;
      }

   
      if (resJson['status_code'] == 403) {
        if (mounted) {
          CommonWidgets.showDialogueBox(
            context: context,
            title: "Access Restricted",
            msg: resJson['description'] ??
                resJson['message'] ??
                "Your account access has been restricted. Please contact support.",
          );
        }
        return;
      }

      if (resJson['allow_access']?.toString().toLowerCase() == "no") {
        if (mounted) {
          CommonWidgets.showDialogueBox(
            context: context,
            title: "Access Restricted",
            msg: resJson['description'] ?? "Login access has been restricted.",
          );
        }
        return;
      }

      LoginModel loginResp = LoginModel.fromJson(resJson);
      print("Role ID: ${loginResp.user?.rolId}");
      if (loginResp.status == "success") {  
        if (loginResp.store != null && loginResp.store!.allowAccess == 'No') {
          if (mounted) {
            CommonWidgets.showDialogueBox(
                context: context,
                title: "Access Restricted",
                msg: loginResp.store!.description ??
                    "Access to this store has been restricted.");
          }
          return;
        }

        if (loginResp.user != null &&
            loginResp.authorisation != null &&
            loginResp.settings != null) {
          appState.token = loginResp.authorisation!.token;
          appState.storeId = loginResp.user!.storeId;
          appState.rolId = loginResp.user!.rolId;
          appState.name = loginResp.user!.name;
          appState.userId = loginResp.user!.id;
          appState.email = loginResp.user!.email;
          appState.vatState = loginResp.settings?.vatState ?? '';
          appState.discountState = loginResp.settings?.discountState ?? '';
          appState.validate_qtySO = loginResp.settings?.soValQtyState ?? '';
          appState.validate_qtySales =
              loginResp.settings?.qtySalesvalidate ?? '';
          appState.attendanceState = loginResp.settings?.attendanceState ?? '';
          appState.printer = loginResp.settings?.printer ?? '';
          appState.dateFormat = loginResp.settings?.dateFormat ?? 'd-M-Y';
          print("Date Format from API: ${AppState().dateFormat}");
          print(
              "Settings object dateFormat = ${loginResp.settings?.dateFormat}");
          print("AppState dateFormat = ${appState.dateFormat}");
 appState.noOfDecimals = loginResp.currency?.noOfDecimals;
appState.taxName = loginResp.tax?.name?.trim();
appState.code = loginResp.currency?.code;
appState.minor = loginResp.currency?.minor;
appState.loginState = 'LOGGED_IN';


try {
  final systemSetup = resJson['system_setup'] as List?;
  if (systemSetup != null) {
    for (var item in systemSetup) {
      if (item['key'] == 'positive_roundoff') {
        appState.roundOffPositive =
            double.tryParse(item['number_value']?.toString() ?? '0') ?? 0;
      } else if (item['key'] == 'negative_roundoff') {
        appState.roundOffNegative =
            double.tryParse(item['number_value']?.toString() ?? '0') ?? 0;
      } else if (item['key'] == 'roundoff_alllowed_in_invoice') {
        appState.roundOffAllowedInInvoice =
            item['flag_value']?.toString().toLowerCase() != 'no';
        print("Round off allowed: ${appState.roundOffAllowedInInvoice}");
      }
    }
  }
} catch (e) {
  print("Round off parse failed (non-blocking): $e");
  appState.roundOffPositive = 0;
  appState.roundOffNegative = 0;
  appState.roundOffAllowedInInvoice = true;
}

await sharedPref.removeAll();
await sharedPref.save("app_state", appState);
await appState.saveTaxName(); 
final apiToken = loginResp.authorisation!.token;
if (apiToken != null && apiToken.toString().isNotEmpty) {
  await TokenStore.save(apiToken.toString(), isLogin: true);
}


await AppAccess.setFromLogin(resJson['app_access']);

// (2026-12-09) remember the email (never the password) and let the phone's
// password manager offer to save the password
await LoginMemory.save(remember: _remember, email: _username.text);
TextInput.finishAutofillContext();

if (mounted) {
  String? route;

  if (AppAccess.current != null) {
 
    if (AppAccess.hasScreen('Management')) {
      route = DashboardScreen.routeName;
    } else if (AppAccess.hasScreen('Home')) {
      route = HomeScreen.routeName;
    } else if (AppAccess.hasScreen('Driver')) {
      route = HomepageDriver.routeName;
    } else if (AppAccess.hasScreen('Store')) {
      route = TransferOptionsPage.routeName;
    } else if (AppAccess.hasScreen('Customer')) {
      route = HomeScreen.routeName; 
    }
  } else {
 
    final rolId = loginResp.user!.rolId;
    if (rolId == 2 || rolId == 5 || rolId == 29) {
      route = HomeScreen.routeName;
    } else if (rolId == 4) {
      route = HomepageDriver.routeName;
    } else if (rolId == 3) {
      route = TransferOptionsPage.routeName;
    } else if (rolId == 7) {
      route = DashboardScreen.routeName;
    }
  }

  if (route != null) {
    Navigator.of(context).pushReplacementNamed(route);
  } else {
    appState.loginState = 'LOGGED_OUT';
    await sharedPref.removeAll();
    await TokenStore.clear();
    await AppAccess.setFromLogin(null);
    CommonWidgets.showDialogueBox(
      context: context,
      title: "No Access",
      msg: "No app access has been set for this user. Ask your admin.",
    );
  }
}
        } else {
          if (mounted) {
            CommonWidgets.showDialogueBox(
                context: context,
                title: "Error",
                           msg: _apiMessage(resJson, "Invalid server response data."));
          }
        }
          } else {
        if (mounted) {
          CommonWidgets.showDialogueBox(
              context: context,
              title: "Error",
              msg: _apiMessage(resJson, "Login failed. Please try again."));
        }
      }
    } catch (e) {
      print("LOGIN EXCEPTION: $e");
      if (mounted) {
        CommonWidgets.showDialogueBox(
            context: context, title: "Error", msg: "An error occurred: $e");
      }
    }
  }
}
