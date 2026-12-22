import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';

/// Shared by a home's search routes. A submitted change outlives its route;
/// reopening waits for pending local changes, never for a search request.
class RecentSearches {
  RecentSearches([this._store]);

  final SearchHistoryStore? _store;
  Future<void> _tail = Future.value();
  SearchHistory? _history;
  AppFailure? failure;

  List<String> get queries => _history?.queries ?? const [];

  Future<void> load() => _enqueue(null);
  Future<void> remember(String query) => _enqueue((h) => h.remember(query));
  Future<void> remove(String query) => _enqueue((h) => h.remove(query));
  Future<void> clear() => _enqueue((_) => SearchHistory());

  Future<void> _enqueue(SearchHistory Function(SearchHistory)? change) =>
      _tail = _tail.then((_) async {
        final store = _store;
        final token = CancellationSource().token;
        if (_history == null && store != null) {
          switch (await store.load(cancellation: token)) {
            case Success(:final value):
              _history = value;
              failure = null;
            case Failure(:final failure):
              this.failure = failure;
              return;
          }
        }
        if (change == null) return;
        final next = change(_history ?? SearchHistory());
        if (_history == next) return;
        if (store != null) {
          final result = await store.save(next, cancellation: token);
          if (result case Failure(:final failure)) {
            this.failure = failure;
            return;
          }
        }
        _history = next;
        failure = null;
      });
}
