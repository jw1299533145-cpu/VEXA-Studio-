class Clip {
  const Clip(this.start, this.end, {this.speed = 1, this.opacity = 1,
      this.filter, this.matrix, this.strength = 1});
  final String? filter;
  final List<double>? matrix;
  final double strength;
  final int start, end; // milliseconds in the source file
  final double speed, opacity;
  int get length => end - start;

  Clip copy({int? start, int? end, double? speed, double? opacity}) => Clip(
      start ?? this.start, end ?? this.end,
      speed: speed ?? this.speed,
      opacity: opacity ?? this.opacity,
      filter: filter,
      matrix: matrix,
      strength: strength);

  Clip withLook(String? name, List<double>? m, double k) => Clip(start, end,
      speed: speed, opacity: opacity, filter: name, matrix: m, strength: k);

  Map<String, dynamic> toJson() =>
      {
        's': start, 'e': end, 'v': speed, 'o': opacity,
        'f': filter, 'm': matrix, 'k': strength, //
      };
  factory Clip.fromJson(Map<String, dynamic> j) => Clip(j['s'], j['e'],
      speed: (j['v'] as num).toDouble(), opacity: (j['o'] as num).toDouble(),
      filter: j['f'],
      matrix: (j['m'] as List?)?.map((v) => (v as num).toDouble()).toList(),
      strength: (j['k'] as num? ?? 1).toDouble());
}

/// Splits clip [i] at source time [at]; ignores cuts too close to an edge.
List<Clip> splitClip(List<Clip> clips, int i, int at) {
  final c = clips[i];
  if (at - c.start < 100 || c.end - at < 100) return clips;
  return [...clips]..replaceRange(i, i + 1, [c.copy(end: at), c.copy(start: at)]);
}
