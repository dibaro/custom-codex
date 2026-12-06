import '../transport.dart';
import 'models.dart';

class QueuedMessage {
  const QueuedMessage({
    required this.id,
    required this.thread,
    required this.input,
    required this.options,
    required this.model,
    required this.effort,
    this.state = 'waiting',
    this.detail = '',
    this.started = 0,
  });

  factory QueuedMessage.fromJson(Json data) => QueuedMessage(
    id: str(data['id']),
    thread: str(data['thread']),
    input: rows(data['input']),
    options: object(data['options']),
    model: str(data['model']),
    effort: str(data['effort']),
    state: str(data['state']),
    detail: str(data['detail']),
    started: data['started'] as int? ?? 0,
  );

  final String id, thread, model, effort, state, detail;
  final List<Json> input;
  final Json options;
  final int started;

  bool get inFlight =>
      state == 'sending' &&
      DateTime.now().millisecondsSinceEpoch - started < 45000;

  String get preview => input
      .map((item) => item['type'] == 'text' ? str(item['text']) : 'Attachment')
      .join(' · ');

  QueuedMessage withState(String state, [String detail = '']) => QueuedMessage(
    id: id,
    thread: thread,
    input: input,
    options: options,
    model: model,
    effort: effort,
    state: state,
    detail: detail,
    started: state == 'sending' ? DateTime.now().millisecondsSinceEpoch : 0,
  );

  Json toJson() => {
    'id': id,
    'thread': thread,
    'input': input,
    'options': options,
    'model': model,
    'effort': effort,
    'state': state,
    'detail': detail,
    'started': started,
  };
}
