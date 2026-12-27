enum ScreenSize {
  compact,
  medium,
  expanded;

  factory ScreenSize.fromWidth(double width) => switch (width) {
    < 600 => compact,
    < 1100 => medium,
    _ => expanded,
  };
}
