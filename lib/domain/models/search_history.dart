import 'value_model.dart';

/// Only explicitly submitted online queries, newest first.
final class SearchHistory extends ValueModel {
  SearchHistory([Iterable<String> queries = const []])
    : queries = List.unmodifiable(
        queries
            .map((q) => q.trim())
            .where((q) => q.isNotEmpty)
            .toSet()
            .take(10),
      );

  final List<String> queries;
  SearchHistory remember(String query) => SearchHistory([query, ...queries]);
  SearchHistory remove(String query) =>
      SearchHistory(queries.where((q) => q != query));

  Map<String, Object> toJson() => {'queries': queries};

  @override
  List<Object?> get values => [queries];
}
