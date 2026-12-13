/// The five moods Judgy can be in, ordered from best to worst.
enum Mood {
  happy,
  suspicious,
  disappointed,
  sad,
  done;

  /// Meter value (0-100) at which Judgy moves *up* into this mood.
  /// Happy is the floor, so it has no threshold.
  int get threshold => switch (this) {
        Mood.happy => 0,
        Mood.suspicious => 20,
        Mood.disappointed => 40,
        Mood.sad => 60,
        Mood.done => 80,
      };

  String get label => switch (this) {
        Mood.happy => 'Happy',
        Mood.suspicious => 'Suspicious',
        Mood.disappointed => 'Disappointed',
        Mood.sad => 'Sad',
        Mood.done => 'Done with you',
      };

  /// One-liner shown under the face.
  String get line => switch (this) {
        Mood.happy => 'Phone down. Love that for you.',
        Mood.suspicious => 'Hmm. What are we looking at?',
        Mood.disappointed => 'Really? Still scrolling?',
        Mood.sad => "I thought we had something.",
        Mood.done => "I'm not even looking anymore.",
      };

  Mood? get next => index < Mood.values.length - 1 ? Mood.values[index + 1] : null;
  Mood? get previous => index > 0 ? Mood.values[index - 1] : null;
}
