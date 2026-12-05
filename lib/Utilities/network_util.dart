import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class NetworkUtil {
  // next three lines makes this class a Singleton
  static NetworkUtil _instance = new NetworkUtil.internal();

  NetworkUtil.internal();

  factory NetworkUtil() => _instance;

  final JsonDecoder _decoder = new JsonDecoder();
  // Error response-ile API body kalayathe status_code koodi cherkkunnu
  Map<String, dynamic> _errorMap(String body, int code) {
    Map<String, dynamic> m = {};
    try {
      final d = json.decode(body);
      if (d is Map<String, dynamic>) m = d;
    } catch (_) {}
    m['status'] = 'error';
    m['status_code'] = code;
    return m;
  }
  Future<Map<String, dynamic>> get(String url, {Map? header}) {
    print(url);
    return http
        .get(
      Uri.parse(url),
      headers: header as Map<String, String>?,
    )
        .then((http.Response response) {
      final String res = response.body;
      final int statusCode = response.statusCode;
      print(res);
      print('Response code: $statusCode');
        if (statusCode < 200 || statusCode > 400 || json == null) {
        if (statusCode == 401 ||
            statusCode == 403 ||
            statusCode == 422 ||
            statusCode >= 500) {
          return _errorMap(res, statusCode);
        }
        throw new Exception("Error while fetching data");
      }
      Map<String, dynamic> resJson = {};
      if (res.contains("status")) {
        resJson = json.decode(response.body);
      } else {
        resJson = {
          'status': "success",
          "result": json.decode(response.body),
        };
      }
      return resJson;
    });
  }

  Future<Map<String, dynamic>> post(String url,
      {Map? headers, body, encoding}) {
    print(headers);
    print(body);
    print(encoding);
    print(url);
    Map<String, dynamic>? resJson;
    return http
        .post(Uri.parse(url),
            body: body,
            headers: headers as Map<String, String>?,
            encoding: encoding)
        .then((http.Response response) {
      final String res = response.body;
      final int statusCode = response.statusCode;
      print("Status code $statusCode");
      if (statusCode < 200 || statusCode > 400 || json == null) {
        if (statusCode == 401 ||
            statusCode == 403 ||
            statusCode == 422 ||
            statusCode >= 500) {
          return _errorMap(res, statusCode);
        }
        throw new Exception("Error while fetching data");
      }
      try {
        resJson = json.decode(response.body);
      } catch (_) {
        // HTML / redirect response (JSON alla)
        return _errorMap('', statusCode);
      }
      return resJson!;
    });
  }
}

class HttpErrorHandling {
  String? status;

  HttpErrorHandling({this.status});
}
