/// Parses a "contains" filter into groups: every term inside a group has to
/// match, and at least one group has to match.
///
/// `coffee && milk || tea` becomes `[[coffee, milk], [tea]]`.
///
/// The title filter has always accepted ", " as "or" (tapping a suggestion adds
/// one), so that stays supported through [commaMeansOr]. Notes are free text in
/// which a comma is just a comma.
List<List<String>> parseContainsFilter(
  String? filter, {
  bool commaMeansOr = false,
}) {
  if (filter == null) return [];
  String input = filter.trim();
  if (commaMeansOr && input.endsWith(",")) {
    input = input.substring(0, input.length - 1);
  }
  final Pattern or = commaMeansOr ? RegExp(r'\|\||, ') : '||';
  return [
    for (final String group in input.split(or))
      [
        for (final String term in group.split('&&'))
          if (term.trim().isNotEmpty) term.trim(),
      ],
  ].where((group) => group.isNotEmpty).toList();
}
