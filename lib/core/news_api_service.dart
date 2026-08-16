import 'package:dio/dio.dart';
import 'package:news_app_c19/models/sources_response.dart';

class NewsApiService {
  final Dio dio;

  NewsApiService(this.dio);

  Future<List<Source>> getSources(String category) async {
    final response = await dio.get(
      "https://newsapi.org/v2/top-headlines/sources",
      queryParameters: {
        "apiKey": "1439cf7466474e67a90667a9fc7fa633",
        "category": category,
      },
    );
    final sourceResponse = SourceResponse.fromJson(response.data);
    print(Source.fromJson(response.data));
    return sourceResponse.sources ?? [];
  }
}
