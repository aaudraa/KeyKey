/// Ana sayfanın selamlaması, günün saatine göre (tasarım belgesi, "Ana
/// sayfa").
enum Greeting { morning, day, evening, night }

/// 05-11 günaydın, 12-17 iyi günler, 18-22 iyi akşamlar, 23-04 iyi geceler.
/// [local] cihazın yerel saatidir.
Greeting greetingAt(DateTime local) => switch (local.hour) {
  >= 5 && < 12 => Greeting.morning,
  >= 12 && < 18 => Greeting.day,
  >= 18 && < 23 => Greeting.evening,
  _ => Greeting.night,
};
