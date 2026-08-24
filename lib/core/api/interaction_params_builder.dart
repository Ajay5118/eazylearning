import '../utils/json_coerce.dart';

/// Builds [GraphPlotterWidget] params from Phase-1 backend interaction content.
///
/// Backend can send either full `params` OR a simplified shape:
/// ```json
/// { "equation": "A * sin(B * x)", "variables": ["A","B"], "ranges": {...} }
/// ```
/// Physics projectile:
/// ```json
/// {
///   "interaction_kind": "physics_projectile",
///   "variables": ["theta", "v"],
///   "ranges": { "theta": [15, 75], "v": [10, 30], "g": [9.8, 9.8] }
/// }
/// ```
class InteractionParamsBuilder {
  InteractionParamsBuilder._();

  static Map<String, dynamic> build(Map<String, dynamic> content) {
    final existing = content['params'];
    if (existing is Map && existing.isNotEmpty) {
      return _normalize(Map<String, dynamic>.from(existing));
    }

    final display = content['display'];
    final variables = content['variables'];
    if (display is Map && variables is Map) {
      if (jsonString(display['type']) == 'slider') {
        return _dualSliderParams(content, Map<String, dynamic>.from(variables));
      }
      return _graphDisplayParams(
        content,
        Map<String, dynamic>.from(display),
        Map<String, dynamic>.from(variables),
      );
    }

    final kind = jsonStringOr(content['interaction_kind']).toLowerCase();
    if (kind.contains('projectile') || kind == 'physics_graph') {
      return _projectileParams(content);
    }

    if (kind.contains('coordinate') ||
        kind == 'plot_point' ||
        kind == 'line_segment') {
      return _coordinateParams(content);
    }

    final equation = jsonString(content['equation']) ??
        jsonString(content['function']);
    if (equation != null && equation.isNotEmpty) {
      return _cartesianFromEquation(content, equation);
    }

    final equations = content['equations'];
    if (equations is Map) {
      return _parametricFromEquations(content, equations);
    }

    return const {};
  }

  /// Handles the `display` + `formula` + `variables`-as-map shape used by
  /// graph steps like: `{"display": {"curves": [...], "markers": [...],
  /// "x_range": [...]}, "formula": {...}, "variables": {"m": {"range": [...],
  /// "default": ..., "label": ..., "unit": ...}, ...}}`.
  static Map<String, dynamic> _graphDisplayParams(
    Map<String, dynamic> content,
    Map<String, dynamic> display,
    Map<String, dynamic> variables,
  ) {
    final varNames = variables.keys.map((e) => e.toString()).toList();
    final ranges = <String, List<double>>{};
    final labels = <String, String>{};
    final units = <String, String>{};
    final defaults = <String, double>{};
    for (final name in varNames) {
      final cfg = variables[name];
      if (cfg is Map) {
        final r = (cfg['range'] as List?)
            ?.map((e) => (e as num).toDouble())
            .toList();
        ranges[name] = (r != null && r.length == 2) ? r : [-5, 5];
        final label = jsonString(cfg['label']);
        if (label != null) labels[name] = label;
        final unit = jsonString(cfg['unit']);
        if (unit != null && unit.isNotEmpty) units[name] = unit;
        final def = cfg['default'];
        if (def is num) defaults[name] = def.toDouble();
      } else {
        ranges[name] = [-5, 5];
      }
    }

    final curvesRaw = (display['curves'] as List?)?.whereType<Map>().toList();
    final curves = (curvesRaw ?? const []).map((c) {
      return {
        'function': c['expression'] ?? c['function'],
        'color': c['color'],
        'label': c['label'],
      };
    }).toList();
    if (curves.isEmpty) {
      final formula = content['formula'];
      if (formula is Map) {
        curves.add({
          'function': formula['expression'],
          'label': jsonString(formula['output_label']),
        });
      }
    }

    final markersRaw = (display['markers'] as List?)
        ?.whereType<Map>()
        .toList();
    final markers = (markersRaw ?? const []).map((m) {
      return {
        'type': m['type'],
        'x': m['x'],
        'y': m['y'],
        'color': m['color'],
      };
    }).toList();

    return _normalize({
      'mode': 'cartesian',
      'variables': varNames,
      'ranges': ranges,
      'curves': curves,
      'markers': markers,
      'xRange': display['x_range'] ?? const [-10, 10],
      'variable_labels': labels,
      'variable_units': units,
      'defaults': defaults,
      'axisVariable': _detectAxisVariable(curves, varNames),
    });
  }

  static final _identifierPattern = RegExp(r'[A-Za-z_][A-Za-z0-9_]*');
  static const _formulaKeywords = {
    'pi', 'e', 'sin', 'cos', 'tan', 'sqrt', 'abs', 'log', 'exp', 'deg', 'rad',
  };

  /// The horizontal-axis variable is whatever identifier the curve
  /// expressions use that *isn't* a slider variable or a known
  /// constant/function — e.g. `v * t` with slider variable `v` implies the
  /// axis variable is `t`, not the hardcoded `x` this widget used to assume.
  static String _detectAxisVariable(
    List<Map<String, dynamic>> curves,
    List<String> sliderVars,
  ) {
    final sliderSet = sliderVars.map((v) => v.toLowerCase()).toSet();
    final found = <String>{};
    for (final c in curves) {
      final fn = c['function'];
      if (fn is! String) continue;
      for (final m in _identifierPattern.allMatches(fn)) {
        final id = m.group(0)!;
        if (sliderSet.contains(id.toLowerCase())) continue;
        if (_formulaKeywords.contains(id.toLowerCase())) continue;
        found.add(id);
      }
    }
    return found.length == 1 ? found.first : 'x';
  }

  /// Handles the `display: {"type": "slider"}` + `formula` + `variables`-as-
  /// map shape used by dual-slider steps: `{"formula": {"expression": ...,
  /// "output_label": ...}, "variables": {"a": {"range": [...], "default":
  /// ...}, ...}}`.
  static Map<String, dynamic> _dualSliderParams(
    Map<String, dynamic> content,
    Map<String, dynamic> variables,
  ) {
    final varNames = variables.keys.map((e) => e.toString()).toList();
    final ranges = <String, List<double>>{};
    final defaults = <String, double>{};
    for (final name in varNames) {
      final cfg = variables[name];
      if (cfg is Map) {
        final r = (cfg['range'] as List?)
            ?.map((e) => (e as num).toDouble())
            .toList();
        ranges[name] = (r != null && r.length == 2) ? r : [0, 10];
        final def = cfg['default'];
        if (def is num) defaults[name] = def.toDouble();
      } else {
        ranges[name] = [0, 10];
      }
    }

    final formula = content['formula'];
    var expression = '0';
    var outputLabel = 'Result';
    if (formula is Map) {
      expression = jsonStringOr(formula['expression'], '0');
      outputLabel = jsonStringOr(formula['output_label'], 'Result');
    }

    return {
      'variables': varNames,
      'ranges': ranges,
      'formula': expression,
      'output': outputLabel,
      'defaults': defaults,
    };
  }

  static Map<String, dynamic> _coordinateParams(Map<String, dynamic> content) {
    final kind = jsonStringOr(content['interaction_kind']).toLowerCase();
    final mode = jsonStringOr(content['mode'], 'point');

    if (mode == 'two_points' || kind.contains('two_point')) {
      return {
        'mode': 'two_points',
        'xRange': content['xRange'] ?? [-10, 10],
        'yRange': content['yRange'] ?? [-10, 10],
        'points': content['points'] ??
            [
              {'id': 'A', 'label': 'A', 'x': 1, 'y': 2},
              {'id': 'B', 'label': 'B', 'x': 5, 'y': 6},
            ],
        'showGrid': true,
        'showSegment': true,
        'showDistance': true,
        'allowInput': true,
        'animateOnChange': true,
      };
    }

    if (mode == 'segment' || kind.contains('segment')) {
      return {
        'mode': 'segment',
        'xRange': content['xRange'] ?? [-10, 10],
        'yRange': content['yRange'] ?? [-10, 10],
        'points': content['points'] ??
            [
              {'id': 'A', 'label': 'A', 'x': 1, 'y': 2},
              {'id': 'B', 'label': 'B', 'x': 5, 'y': 6},
            ],
        'showGrid': true,
        'showSegment': true,
        'allowInput': true,
        'animateOnChange': true,
      };
    }

    return {
      'mode': 'point',
      'xRange': content['xRange'] ?? [-10, 10],
      'yRange': content['yRange'] ?? [-10, 10],
      'points': content['points'] ??
          [
            {'id': 'P', 'label': 'P', 'x': 0, 'y': 0, 'draggable': true},
          ],
      'showGrid': true,
      'showSegment': false,
      'allowInput': true,
      'animateOnChange': true,
    };
  }

  static Map<String, dynamic> _cartesianFromEquation(
    Map<String, dynamic> content,
    String equation,
  ) {
    final variables = _readVariables(content);
    final ranges = _readRanges(content, variables);
    final xRange = _readRangePair(content['xRange'], const [-6.28, 6.28]);
    final yRange = _readRangePair(content['yRange'], const [-2, 2]);

    return _normalize({
      'mode': 'cartesian',
      'function': equation,
      'label': jsonString(content['label']) ?? 'f(x)',
      'variables': variables,
      'ranges': ranges,
      'xRange': xRange,
      'yRange': yRange,
      'variable_labels': content['variable_labels'],
      'variable_units': content['variable_units'],
    });
  }

  static Map<String, dynamic> _parametricFromEquations(
    Map<String, dynamic> content,
    Map equations,
  ) {
    final variables = _readVariables(content);
    final ranges = _readRanges(content, variables);
    final tRange = _readRangePair(
      content['parameter_range'] ?? content['t_range'],
      const [0, 4],
    );

    return _normalize({
      'mode': 'parametric',
      'parameter': jsonStringOr(content['parameter'], 't'),
      'parameter_range': tRange,
      'x_function': jsonFormulaString(equations['x']),
      'y_function': jsonFormulaString(equations['y']),
      'variables': variables,
      'ranges': ranges,
      'xRange': _readRangePair(content['xRange'], const [0, 80]),
      'yRange': _readRangePair(content['yRange'], const [0, 25]),
      'variable_labels': content['variable_labels'] ??
          const {'theta': 'θ', 't': 't', 'v': 'v', 'g': 'g'},
      'variable_units': content['variable_units'] ??
          const {'theta': '°', 'v': 'm/s', 'g': 'm/s²'},
    });
  }

  static Map<String, dynamic> _projectileParams(Map<String, dynamic> content) {
    final variables = List<String>.from(_readVariables(content));
    if (!variables.contains('g')) {
      variables.add('g');
    }
    final ranges = _readRanges(content, variables);
    ranges.putIfAbsent('g', () => [9.8, 9.8]);
    ranges.putIfAbsent('theta', () => [15, 75]);
    ranges.putIfAbsent('v', () => [10, 30]);

    return _normalize({
      'mode': 'parametric',
      'parameter': 't',
      'parameter_range': _readRangePair(content['parameter_range'], const [0, 5]),
      'x_function': jsonString(content['x_equation']) ??
          'v * cos(deg(theta)) * t',
      'y_function': jsonString(content['y_equation']) ??
          'v * sin(deg(theta)) * t - 0.5 * g * t * t',
      'variables': variables,
      'ranges': ranges,
      'xRange': _readRangePair(content['xRange'], const [0, 80]),
      'yRange': _readRangePair(content['yRange'], const [0, 25]),
      'variable_labels': content['variable_labels'] ??
          const {'theta': 'θ', 'v': 'v', 'g': 'g', 't': 't'},
      'variable_units': content['variable_units'] ??
          const {'theta': '°', 'v': 'm/s', 'g': 'm/s²'},
    });
  }

  static List<String> _readVariables(Map<String, dynamic> content) {
    final fromList = (content['variables'] as List?)
        ?.map((e) => e.toString())
        .where((v) => v.isNotEmpty && v != 'x' && v != 't')
        .toList();
    if (fromList != null && fromList.isNotEmpty) return fromList;

    final ranges = content['ranges'];
    if (ranges is Map) {
      return ranges.keys.map((e) => e.toString()).toList();
    }
    return const [];
  }

  static Map<String, List<double>> _readRanges(
    Map<String, dynamic> content,
    List<String> variables,
  ) {
    final raw = (content['ranges'] as Map?) ?? const {};
    final out = <String, List<double>>{};
    for (final v in variables) {
      final r = (raw[v] as List?)?.map((e) => (e as num).toDouble()).toList();
      out[v] = (r != null && r.length == 2) ? r : _defaultRange(v);
    }
    return out;
  }

  static List<double> _defaultRange(String variable) {
    switch (variable) {
      case 'theta':
        return [15, 75];
      case 'v':
        return [10, 30];
      case 'g':
        return [9.8, 9.8];
      case 'A':
        return [0.5, 2];
      case 'B':
        return [1, 3];
      case 'C':
        return [-3.14, 3.14];
      default:
        return [-5, 5];
    }
  }

  static List<double> _readRangePair(dynamic raw, List<double> fallback) {
    if (raw is List && raw.length >= 2) {
      return [raw[0].toDouble(), raw[1].toDouble()];
    }
    return fallback;
  }

  static Map<String, dynamic> _normalize(Map<String, dynamic> params) {
    final mode = jsonStringOr(params['mode'], 'cartesian');
    params['mode'] = mode;
    if (!params.containsKey('yRange') && params['xRange'] is List) {
      params['yRange'] = params['xRange'];
    }
    return params;
  }
}
