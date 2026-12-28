const neutral = <double>[0, 1, 1, 0, 0, 0]; // brightness..fade

class Clip {
  const Clip(this.start, this.end,
      {this.speed = 1,
      this.opacity = 1,
      this.filter,
      this.matrix,
      this.strength = 1,
      this.volume = 1,
      this.transition,
      this.span = 600,
      this.way = 'left',
      this.ease = 'easeInOut',
      this.adjust = neutral,
      this.reverse = false});
  final int start, end; // milliseconds in the source file
  final double speed, opacity, strength, volume;
  final String? filter, transition;
  final List<double>? matrix;
  final List<double> adjust;
  final bool reverse;
  final int span; // transition milliseconds
  final String way, ease;
  int get length => end - start;
  bool get adjusted =>
      List.generate(6, (i) => adjust[i] != neutral[i]).contains(true);

  Clip copy({int? start, int? end, double? speed, double? opacity}) =>
      Clip.fromJson({
        ...toJson(),
        's': start ?? this.start,
        'e': end ?? this.end,
        'v': speed ?? this.speed,
        'o': opacity ?? this.opacity,
      });
  Clip withLook(String? name, List<double>? m, double k) =>
      Clip.fromJson({...toJson(), 'f': name, 'm': m, 'k': k});
  Clip withSound(double v) => Clip.fromJson({...toJson(), 'u': v});
  Clip withTransition(String? t) => Clip.fromJson({...toJson(), 't': t});
  Clip withAdjust(List<double> a) => Clip.fromJson({...toJson(), 'j': a});
  Clip withReverse(bool r) => Clip.fromJson({...toJson(), 'r': r});

  Map<String, dynamic> toJson() => {
        's': start, 'e': end, 'v': speed, 'o': opacity, //
        'f': filter, 'm': matrix, 'k': strength,
        'u': volume, 't': transition, 'j': adjust, 'r': reverse,
        'n': span, 'd': way, 'c': ease,
      };

  factory Clip.fromJson(Map<String, dynamic> j) {
    List<double>? list(Object? v) =>
        (v as List?)?.map((e) => (e as num).toDouble()).toList();
    double number(String k) => (j[k] as num? ?? 1).toDouble();
    return Clip(j['s'], j['e'],
        speed: number('v'),
        opacity: number('o'),
        filter: j['f'],
        matrix: list(j['m']),
        strength: number('k'),
        volume: number('u'),
        transition: j['t'],
        span: j['n'] as int? ?? 600,
        way: j['d'] as String? ?? 'left',
        ease: j['c'] as String? ?? 'easeInOut',
        adjust: list(j['j']) ?? neutral,
        reverse: j['r'] == true);
  }
}

/// Splits clip [i] at source time [at]; ignores cuts too close to an edge.
List<Clip> splitClip(List<Clip> clips, int i, int at) {
  final c = clips[i];
  if (at - c.start < 100 || c.end - at < 100) return clips;
  return [...clips]..replaceRange(
      i, i + 1, [c.copy(end: at).withTransition(null), c.copy(start: at)]);
}
