/// Связь с соперником: по локальной сети ([NetSession]) или через интернет
/// ([OnlineSession]). Экран партии не знает, какой из способов используется.
abstract class GameLink {
  bool get isHost;
  bool get connected;

  /// Вызывается при смене состояния соединения.
  set onChange(void Function()? f);
  set onMessage(void Function(Map<String, dynamic>)? h);

  /// Завершается, когда соперник подключился впервые.
  Future<void> get firstConnected;
  void send(Map<String, dynamic> m);
  Future<void> close();
}
