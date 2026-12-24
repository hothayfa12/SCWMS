import 'package:dio/browser.dart';
import 'package:dio/dio.dart';

void configureBrowserAdapter(Dio dio) {
  dio.httpClientAdapter = BrowserHttpClientAdapter(withCredentials: true);
}
