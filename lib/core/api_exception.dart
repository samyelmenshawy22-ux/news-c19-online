/// The single error type the data layer throws.
///
/// Everything above this layer (widgets today, ViewModels next) reads
/// [message] and never needs to import `dio`.
class ApiException implements Exception {
  /// Message that is safe to show to the user.
  final String message;

  /// HTTP status code, when the failure came from a server response.
  final int? statusCode;

  /// The original error, kept for logging only.
  final Object? cause;

  const ApiException(this.message, {this.statusCode, this.cause});

  @override
  String toString() => message;
}
