/// Translations bundled with the app. Each licence was read on eBible.org.
class Source {
  const Source({
    required this.id,
    required this.abbreviation,
    required this.name,
    required this.ebibleId,
    required this.licence,
  });

  final String id;
  final String abbreviation;
  final String name;
  final String ebibleId;
  final String licence;

  Uri get url =>
      Uri.parse('https://ebible.org/Scriptures/${ebibleId}_usfm.zip');

  Uri get plainTextUrl =>
      Uri.parse('https://ebible.org/Scriptures/${ebibleId}_vpl.zip');

  Uri get detailsUrl =>
      Uri.parse('https://ebible.org/Scriptures/details.php?id=$ebibleId');
}

const sources = [
  Source(
    id: 'kjv',
    abbreviation: 'KJV',
    name: 'King James Version',
    ebibleId: 'eng-kjv2006',
    licence:
        'Public domain. In the United Kingdom printing is subject to letters '
        'patent held by the Crown.',
  ),
  Source(
    id: 'web',
    abbreviation: 'WEB',
    name: 'World English Bible',
    ebibleId: 'engwebp',
    licence:
        'Public domain. "World English Bible" is a trademark of eBible.org.',
  ),
  Source(
    id: 'bsb',
    abbreviation: 'BSB',
    name: 'Berean Standard Bible',
    ebibleId: 'engbsb',
    licence: 'Public domain.',
  ),
];

/// Links between verses, voted on by readers of OpenBible.info. The licence was
/// read in the footer of https://www.openbible.info/labs/cross-references/.
final linksUrl = Uri.parse(
  'https://a.openbible.info/data/cross-references.zip',
);

/// Where downloads are kept. Not committed.
const sourceDirectory = 'build/sources';
