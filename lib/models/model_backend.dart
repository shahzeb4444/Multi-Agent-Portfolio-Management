/// Which models run the debate agents: the local model, Claude or Codex
/// (backend `trader/` D41, this repo D15). The choice is a menu switch, saved
/// per user (`profiles.model_backend`), and sent with every debate as
/// `backend`. Every model call of that debate (bull, bear, judge and the
/// faithfulness checks) uses it.
library;

import 'debate.dart';

enum ModelBackend {
  local('local', 'Local', 'The local model on the team\'s machine (Ollama).'),
  claude('claude', 'Claude', 'Claude models, through the signed-in Claude Code CLI on the backend machine.'),
  codex('codex', 'Codex', 'OpenAI Codex models, through the signed-in Codex CLI on the backend machine.');

  const ModelBackend(this.id, this.label, this.description);

  /// The value the backend and the database use.
  final String id;
  final String label;
  final String description;

  /// [id] read back; anything unknown is [ModelBackend.local], the default.
  static ModelBackend fromId(Object? id) =>
      ModelBackend.values.firstWhere((b) => b.id == id, orElse: () => ModelBackend.local);
}

/// How hard Codex thinks before it answers (backend `trader/` D43). It is a
/// speed against care choice: low is faster and cheaper, high is slower. Only
/// the Codex backend takes it; Claude and the local model ignore it. [standard]
/// sends nothing, so the Codex CLI keeps its own setting.
enum ReasoningEffort {
  standard(null, 'Default', 'Send nothing: Codex keeps the effort set in its own config.'),
  low('low', 'Low', 'Fastest and cheapest. Check that the answers and faithfulness scores hold up.'),
  medium('medium', 'Medium', 'In between.'),
  high('high', 'High', 'Slowest. Thinks the longest before each answer.');

  const ReasoningEffort(this.id, this.label, this.description);

  /// The value of `effort` in the request, or null for [standard].
  final String? id;
  final String label;
  final String description;
}

/// One row of `GET /model/backends`: whether the debate service has this
/// backend set up.
class BackendStatus {
  const BackendStatus({
    required this.backend,
    required this.provider,
    required this.model,
    required this.configured,
    this.problem = '',
    this.isDefault = false,
  });

  final ModelBackend backend;
  final String provider;

  /// Empty means the CLI's own default model.
  final String model;
  final bool configured;
  final String problem;
  final bool isDefault;

  static List<BackendStatus> listFromJson(Object? json) {
    if (json is! Map || json['backends'] is! List) {
      throw const FormatException('the reply has no "backends" list');
    }
    return [
      for (final b in json['backends'] as List)
        if (b is Map && ModelBackend.values.any((x) => x.id == b['id']))
          BackendStatus(
            backend: ModelBackend.fromId(b['id']),
            provider: '${b['provider'] ?? ''}',
            model: '${b['model'] ?? ''}',
            configured: b['configured'] == true,
            problem: '${b['problem'] ?? ''}',
            isDefault: b['is_default'] == true,
          ),
    ];
  }
}

/// A debate the user ran and saved (`debate_sessions`): the summary for the
/// list, and the backend's whole reply so it can be shown again.
class SavedDebate {
  const SavedDebate({
    this.id,
    required this.runId,
    required this.ticker,
    required this.asOf,
    required this.horizonDays,
    required this.level,
    required this.backend,
    required this.provider,
    required this.model,
    this.plainDirection,
    this.finalDirection,
    this.finalConfidence,
    this.abstained,
    this.faithComposite,
    required this.payload,
    this.createdAt,
  });

  /// Null until stored.
  final String? id;
  final String runId;
  final String ticker;
  final DateTime asOf;
  final int horizonDays;
  final String level;
  final ModelBackend backend;
  final String provider;
  final String model;
  final String? plainDirection;
  final String? finalDirection;
  final double? finalConfidence;
  final bool? abstained;
  final double? faithComposite;

  /// The `POST /debate` reply as received.
  final Map<String, Object?> payload;
  final DateTime? createdAt;

  /// The saved reply read back; throws [FormatException] if it no longer
  /// matches the contract.
  DebateResult get result => DebateResult.fromJson(payload);

  /// Built from a finished debate. Null when [result] has no raw reply
  /// (a result built in code, not read from the backend).
  static SavedDebate? fromResult(DebateResult result, DebateRequest request, ModelBackend backend) {
    final raw = result.raw;
    if (raw == null) return null;
    final run = result.run;
    final asOf = DateTime.tryParse(run.asOf);
    if (asOf == null) return null;
    return SavedDebate(
      runId: run.runId,
      ticker: run.ticker,
      asOf: asOf,
      horizonDays: run.horizonDays,
      level: run.faithfulness?.level ?? request.level,
      backend: backend,
      provider: run.provider,
      model: run.model,
      plainDirection: run.plainPrediction?.direction,
      finalDirection: (run.finalPrediction ?? run.plainPrediction)?.direction,
      finalConfidence: (run.finalPrediction ?? run.plainPrediction)?.confidence,
      abstained: (run.finalPrediction ?? run.plainPrediction)?.abstained,
      faithComposite: run.faithfulness?.composite,
      payload: raw,
    );
  }
}
