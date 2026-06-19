import 'dart:math' as math;

/// A tiny, dependency-free arithmetic expression evaluator.
///
/// Supports: + - * / ^, unary minus, parentheses, variables, the constants
/// PI/E, and the functions sin, cos, tan, sqrt, abs, log, exp.
/// Used to drive live outputs from JSON-defined formulas like "PI * r * r * h".
class Formula {
  Formula._(this._tokens);

  final List<_Token> _tokens;

  factory Formula.parse(String input) => Formula._(_tokenize(input));

  /// Evaluate with the given variable bindings. Returns NaN on malformed input
  /// rather than throwing, so a bad JSON formula can't crash the lesson.
  double evaluate(Map<String, double> vars) {
    try {
      final parser = _Parser(_tokens, vars);
      final result = parser.parseExpression();
      if (!parser.atEnd) return double.nan;
      return result;
    } catch (_) {
      return double.nan;
    }
  }

  static List<_Token> _tokenize(String s) {
    final tokens = <_Token>[];
    var i = 0;
    while (i < s.length) {
      final c = s[i];
      if (c.trim().isEmpty) {
        i++;
        continue;
      }
      if (_isDigit(c) || c == '.') {
        final start = i;
        while (i < s.length && (_isDigit(s[i]) || s[i] == '.')) {
          i++;
        }
        tokens.add(_Token(_TokenType.number, s.substring(start, i)));
        continue;
      }
      if (_isAlpha(c)) {
        final start = i;
        while (i < s.length && (_isAlpha(s[i]) || _isDigit(s[i]))) {
          i++;
        }
        tokens.add(_Token(_TokenType.identifier, s.substring(start, i)));
        continue;
      }
      if ('+-*/^(),'.contains(c)) {
        tokens.add(_Token(_TokenType.symbol, c));
        i++;
        continue;
      }
      // Unknown character — skip.
      i++;
    }
    return tokens;
  }

  static bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
  static bool _isAlpha(String c) {
    final u = c.codeUnitAt(0);
    return (u >= 65 && u <= 90) || (u >= 97 && u <= 122) || c == '_';
  }
}

enum _TokenType { number, identifier, symbol }

class _Token {
  _Token(this.type, this.value);
  final _TokenType type;
  final String value;
}

class _Parser {
  _Parser(this._tokens, this._vars);

  final List<_Token> _tokens;
  final Map<String, double> _vars;
  int _pos = 0;

  bool get atEnd => _pos >= _tokens.length;
  _Token? get _peek => atEnd ? null : _tokens[_pos];
  _Token _next() => _tokens[_pos++];

  bool _matchSymbol(String s) {
    final t = _peek;
    if (t != null && t.type == _TokenType.symbol && t.value == s) {
      _pos++;
      return true;
    }
    return false;
  }

  // expression := term (('+' | '-') term)*
  double parseExpression() {
    var value = _parseTerm();
    while (true) {
      if (_matchSymbol('+')) {
        value += _parseTerm();
      } else if (_matchSymbol('-')) {
        value -= _parseTerm();
      } else {
        break;
      }
    }
    return value;
  }

  // term := power (('*' | '/') power)*
  double _parseTerm() {
    var value = _parsePower();
    while (true) {
      if (_matchSymbol('*')) {
        value *= _parsePower();
      } else if (_matchSymbol('/')) {
        value /= _parsePower();
      } else {
        break;
      }
    }
    return value;
  }

  // power := unary ('^' power)?  (right-associative)
  double _parsePower() {
    final base = _parseUnary();
    if (_matchSymbol('^')) {
      return math.pow(base, _parsePower()).toDouble();
    }
    return base;
  }

  // unary := '-' unary | primary
  double _parseUnary() {
    if (_matchSymbol('-')) return -_parseUnary();
    if (_matchSymbol('+')) return _parseUnary();
    return _parsePrimary();
  }

  double _parsePrimary() {
    final t = _peek;
    if (t == null) throw const FormatException('unexpected end');

    if (_matchSymbol('(')) {
      final v = parseExpression();
      if (!_matchSymbol(')')) throw const FormatException('missing )');
      return v;
    }

    if (t.type == _TokenType.number) {
      _next();
      return double.parse(t.value);
    }

    if (t.type == _TokenType.identifier) {
      _next();
      // Function call?
      if (_peek?.value == '(' && _peek?.type == _TokenType.symbol) {
        _matchSymbol('(');
        final arg = parseExpression();
        if (!_matchSymbol(')')) throw const FormatException('missing )');
        return _applyFunction(t.value, arg);
      }
      return _resolve(t.value);
    }

    throw FormatException('unexpected token ${t.value}');
  }

  double _resolve(String name) {
    switch (name.toUpperCase()) {
      case 'PI':
        return math.pi;
      case 'E':
        return math.e;
    }
    final v = _vars[name];
    if (v == null) throw FormatException('unknown variable $name');
    return v;
  }

  double _applyFunction(String name, double arg) {
    switch (name.toLowerCase()) {
      case 'sin':
        return math.sin(arg);
      case 'cos':
        return math.cos(arg);
      case 'tan':
        return math.tan(arg);
      case 'sqrt':
        return math.sqrt(arg);
      case 'abs':
        return arg.abs();
      case 'log':
        return math.log(arg);
      case 'exp':
        return math.exp(arg);
      case 'deg':
        return arg * math.pi / 180;
      case 'rad':
        return arg;
      default:
        throw FormatException('unknown function $name');
    }
  }
}
