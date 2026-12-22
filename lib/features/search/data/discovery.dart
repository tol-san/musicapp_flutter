part of '../../music/home_page.dart';

const _discover = [
  _Result.playlist('New Music Friday', 'pop', 'VannDa, NIKI, NewJeans', [
    'New releases',
    'Pop',
  ]),
  _Result.playlist('Discover Weekly', 'mountain', 'Fresh picks for your week', [
    'Made for you',
    'Indie',
  ]),
  _Result.playlist(
    'Release Radar',
    'stage',
    'New tracks from artists you love',
    ['New releases'],
  ),
  _Result.playlist('Fresh Finds', 'clouds', 'Indie gems and rising voices', [
    'Indie',
    'New releases',
    'Made for you',
  ]),
];
const _editors = [
  _Result.playlist('Khmer Hits', 'artist5', 'VannDa, Suly Pheng, G-Devith', [
    'Khmer hits',
    'Hip-Hop',
  ]),
  _Result.playlist(
    'Pop Rising',
    'artist4',
    'Sabrina Carpenter, Olivia Rodrigo, NIKI',
    ['Pop'],
  ),
  _Result.playlist('After Hours', 'neon', 'M83, The Weeknd, Dua Lipa', [
    'Night drive',
    'Party',
    'Dance',
  ]),
  _Result.playlist('Unplugged', 'guitar', 'Suly Pheng, Keshi, Ed Sheeran', [
    'Acoustic',
    'Chill',
  ]),
];
const _personal = [
  _Result.playlist('Daylight', 'sunset', 'Warm pop for slow mornings', [
    'Chill',
    'Made for you',
  ]),
  _Result.playlist('On Repeat', 'vinyl', 'Your most played songs', [
    'Made for you',
  ]),
  _Result.playlist('Repeat Rewind', 'road', 'Songs you used to love', [
    'Made for you',
  ]),
];
const _releases = [
  _Result('BURN', 'Song', 'live', [
    'Hip-Hop',
    'Party',
    'Khmer hits',
    'New releases',
  ], 'VannDa'),
  _Result('Bloom', 'Album', 'flowers', [
    'New releases',
    'Indie',
  ], 'The Paper Kites'),
  _Result('Super Shy', 'Song', 'pop', [
    'K-Pop',
    'Pop',
    'Dance',
    'Charts',
    'New releases',
  ], 'NewJeans'),
  _Result('Golden Hour', 'Song', 'sunset', [
    'Pop',
    'Charts',
    'Acoustic',
    'New releases',
  ], 'JVKE'),
];
const _charts = [
  _Result.playlist('Top 50 Global', 'ocean', 'This week around the world', [
    'Charts',
  ]),
  _Result.playlist('Top 50 Cambodia', 'city', 'The biggest songs in Cambodia', [
    'Charts',
    'Khmer hits',
  ]),
  _Result.playlist('Viral 50', 'neon', 'Tracks taking off worldwide', [
    'Charts',
    'Trending',
  ]),
];
const _daily = [
  _Result.playlist(
    'Daily Mix 01',
    'artist5',
    'VannDa, Suly Pheng, La Cima and more',
    ['Made for you', 'Khmer hits'],
  ),
  _Result.playlist('Daily Mix 02', 'artist2', 'NIKI, Keshi, Joji and more', [
    'Made for you',
    'R&B',
  ]),
  _Result.playlist('Daily Mix 03', 'artist3', 'M83, HONNE, LANY and more', [
    'Made for you',
    'Indie',
  ]),
];
const _spotlight = [
  _Result.playlist(
    'Women of Pop',
    'chill',
    'Olivia Rodrigo, Dua Lipa, Ariana Grande',
    ['Pop'],
  ),
  _Result.playlist(
    'Indie Voices',
    'flowers',
    'Clairo, Laufey, Phoebe Bridgers',
    ['Indie'],
  ),
  _Result.playlist('Women of K-Pop', 'artist4', 'IVE, aespa, NewJeans', [
    'K-Pop',
  ]),
];
const _artistMixes = [
  _Result.playlist('VannDa Mix', 'artist5', 'G-Devith, Tena and more', [
    'Hip-Hop',
    'Khmer hits',
  ]),
  _Result.playlist('NIKI Mix', 'artist2', 'Keshi, Joji and more', [
    'R&B',
    'Chill',
  ]),
  _Result.playlist('Suly Pheng Mix', 'artist1', 'Tena, Kwan and more', [
    'Khmer hits',
    'Acoustic',
  ]),
];

const _extraCategories = <_Category>[
  ('R&B', 'artist2', Color(0xff9e5100)),
  ('Trending', 'live', Color(0xffa51756)),
  ('Rock', 'guitar', Color(0xff007861)),
  ('Workout', 'stage', Color(0xff445389)),
  ('Sleep', 'clouds', Color(0xff294278)),
  ('Love', 'flowers', Color(0xffad2269)),
  ('Travel', 'road', Color(0xff146d98)),
  ('Jazz', 'vinyl', Color(0xff784635)),
  ('Soul', 'artist1', Color(0xffa43126)),
  ('Classical', 'mountain', Color(0xff60589e)),
  ('Ambient', 'forest', Color(0xff286845)),
  ('Summer', 'ocean', Color(0xffa24b22)),
];
const _extraPlaylists = [
  _Result.playlist(
    'Guitar Heroes',
    'guitar',
    'Classic riffs and rock anthems',
    ['Rock'],
  ),
  _Result.playlist('Power Hour', 'stage', 'High energy training tracks', [
    'Workout',
    'Dance',
  ]),
  _Result.playlist('Deep Sleep', 'clouds', 'Quiet instrumentals', [
    'Sleep',
    'Ambient',
  ]),
  _Result.playlist('Love Letters', 'flowers', 'Acoustic love songs', [
    'Love',
    'Acoustic',
  ]),
  _Result.playlist('Road Trip', 'road', 'Sunny sing-alongs', [
    'Travel',
    'Summer',
  ]),
  _Result.playlist('Late Night Jazz', 'vinyl', 'Smooth jazz and soul', [
    'Jazz',
    'Soul',
  ]),
  _Result.playlist('Soft Piano', 'forest', 'Piano pieces for quiet hours', [
    'Classical',
    'Focus',
  ]),
];
