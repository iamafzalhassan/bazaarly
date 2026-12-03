class DayClosedException implements Exception {
  const DayClosedException();

  String get message => 'Today is closed. Reopen it on the Today screen before taking money.';

  @override
  String toString() => 'DayClosedException()';
}
