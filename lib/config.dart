// Both values are meant to ship inside the app. The publishable key only lets a
// caller do what the database's row-level security allows. Never put a secret or
// service-role key here.
//
// Point the app at another project with:
//   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://wjxhhwsegsogcqcdgmbo.supabase.co',
);

const supabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable_0lQZoOimYlWISh_SQ1ZtKg_aVczHXuC',
);
