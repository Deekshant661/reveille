/// A value that is either a success ([Ok]) or a failure ([Err]).
///
/// Platform channel calls and database operations return this rather than
/// throwing. The reason is specific to this app rather than a general taste for
/// functional style: the two places failure actually happens — the alarm
/// channel and the mission engine — both fail in *expected*, enumerable ways.
/// `exact_alarm_denied` is not an exceptional condition, it is a permission the
/// user has not granted yet, and it must be routed into the permission wizard.
/// An exception invites a bare `catch` that swallows it, and a swallowed alarm
/// failure is a user who does not wake up.
///
/// Making failure part of the return type means the analyzer, not code review,
/// is what notices an unhandled case.
sealed class Result<T, E> {
  const Result();

  /// Wraps a successful value.
  const factory Result.ok(T value) = Ok<T, E>;

  /// Wraps a failure.
  const factory Result.err(E error) = Err<T, E>;

  bool get isOk => this is Ok<T, E>;
  bool get isErr => this is Err<T, E>;

  /// The success value, or null. Prefer pattern matching over this — it exists
  /// for the cases where a null-coalescing read genuinely is what you want.
  T? get valueOrNull => switch (this) {
    Ok<T, E>(:final value) => value,
    Err<T, E>() => null,
  };

  /// The failure, or null.
  E? get errorOrNull => switch (this) {
    Ok<T, E>() => null,
    Err<T, E>(:final error) => error,
  };

  /// The success value, or [fallback] if this is an [Err].
  T unwrapOr(T fallback) => switch (this) {
    Ok<T, E>(:final value) => value,
    Err<T, E>() => fallback,
  };

  /// The success value, or the result of [recover] applied to the failure.
  T unwrapOrElse(T Function(E error) recover) => switch (this) {
    Ok<T, E>(:final value) => value,
    Err<T, E>(:final error) => recover(error),
  };

  /// Transforms a success value, leaving a failure untouched.
  Result<U, E> map<U>(U Function(T value) transform) => switch (this) {
    Ok<T, E>(:final value) => Ok<U, E>(transform(value)),
    Err<T, E>(:final error) => Err<U, E>(error),
  };

  /// Transforms a failure, leaving a success untouched. Used to turn a raw
  /// `reason` string from a platform channel into a typed failure enum.
  Result<T, F> mapErr<F>(F Function(E error) transform) => switch (this) {
    Ok<T, E>(:final value) => Ok<T, F>(value),
    Err<T, E>(:final error) => Err<T, F>(transform(error)),
  };

  /// Chains another fallible operation. The failure type must match, which is
  /// what stops a chain from quietly widening what can go wrong.
  Result<U, E> flatMap<U>(Result<U, E> Function(T value) next) =>
      switch (this) {
        Ok<T, E>(:final value) => next(value),
        Err<T, E>(:final error) => Err<U, E>(error),
      };

  /// Collapses both branches into a single value.
  U fold<U>(U Function(T value) onOk, U Function(E error) onErr) =>
      switch (this) {
        Ok<T, E>(:final value) => onOk(value),
        Err<T, E>(:final error) => onErr(error),
      };
}

/// A successful [Result].
final class Ok<T, E> extends Result<T, E> {
  const Ok(this.value);

  final T value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Ok<T, E> && other.value == value;

  @override
  int get hashCode => Object.hash(Ok, value);

  @override
  String toString() => 'Ok($value)';
}

/// A failed [Result].
final class Err<T, E> extends Result<T, E> {
  const Err(this.error);

  final E error;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Err<T, E> && other.error == error;

  @override
  int get hashCode => Object.hash(Err, error);

  @override
  String toString() => 'Err($error)';
}
