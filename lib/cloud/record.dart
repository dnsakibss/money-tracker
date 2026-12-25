/// One thing the user entered, in the form that is stored online.
///
/// The first letter of [id] says what it is: `c:` a category, `e:` an entry,
/// `b:` the budget of a category, `g:` the savings goal set in a month.
class CloudRecord {
  const CloudRecord({
    required this.id,
    required this.updatedAt,
    this.deleted = false,
    this.data = const {},
  });

  final String id;

  /// When the user last changed it, in milliseconds. The newest change wins.
  final int updatedAt;
  final bool deleted;
  final Map<String, Object?> data;

  String get type => id.substring(0, 2);
  String get key => id.substring(2);
}
