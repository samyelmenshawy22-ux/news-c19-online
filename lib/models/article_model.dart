class ArticleModel {
  final String sourceName;
  final String? author;
  final String title;
  final String? description;
  final String url;
  final String? urlToImage;
  final String publishedAt;

  ArticleModel({
    required this.sourceName,
    required this.author,
    required this.title,
    required this.description,
    required this.url,
    required this.urlToImage,
    required this.publishedAt,
  });

  factory ArticleModel.fromJson(Map<String, dynamic> json) {
    return ArticleModel(
      sourceName: (json['source']?['name'] as String?) ?? '',
      author: json['author'] as String?,
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      url: (json['url'] as String?) ?? '',
      urlToImage: json['urlToImage'] as String?,
      publishedAt: (json['publishedAt'] as String?) ?? '',
    );
  }
}
