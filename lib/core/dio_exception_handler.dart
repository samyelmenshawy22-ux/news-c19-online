import 'package:dio/dio.dart';

import 'api_exception.dart';

/// Maps anything thrown while calling the API into an [ApiException] carrying a
/// friendly [ApiException.message].
ApiException mapApiException(Object error) {
  if (error is ApiException) return error;
  if (error is DioException) {
    return ApiException(
      _friendlyMessage(error),
      statusCode: error.response?.statusCode,
      cause: error,
    );
  }
  return ApiException(
    'Received unexpected data from the server.',
    cause: error,
  );
}

String _friendlyMessage(DioException error) {
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return 'The request timed out. Please try again.';
    case DioExceptionType.connectionError:
      return 'No internet connection. Please check your network.';
    case DioExceptionType.badResponse:
      return _messageForResponse(error.response);
    case DioExceptionType.cancel:
      return 'Request was cancelled.';
    default:
      return 'Something went wrong. Please try again.';
  }
}

/// News API sends its own explanation on failures, e.g.
/// `{"status":"error","code":"apiKeyInvalid","message":"..."}`. Prefer it over
/// our generic text when it is there.
String _messageForResponse(Response? response) {
  final data = response?.data;
  if (data is Map && data['message'] is String) {
    return data['message'] as String;
  }
  return _messageForStatus(response?.statusCode);
}

String _messageForStatus(int? code) {
  if (code == null) return 'Server error occurred.';
  if (code == 401 || code == 403) return 'Unauthorized request.';
  if (code == 404) return 'Requested resource not found.';
  if (code >= 500) return 'Server error. Please try again later.';
  return 'Request failed ($code).';
}
