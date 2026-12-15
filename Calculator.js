.pragma library

var ARITH_LEXER = /\s*(?:((?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+\-]?\d+)?)|([+\-*/^()]))/gy
var HAS_OPERATOR = /[+\-*/^()]/
var TRAILING_WS = /^\s*$/
var CONV_RE = /^(-?(?:\d+(?:\.\d*)?|\.\d+)(?:e[+\-]?\d+)?)\s*([a-z°]+)\s+to\s+([a-z°]+)$/i

function formatNumber(value) {
  if (!isFinite(value)) return ""
  if (Math.abs(value) < 1e-12) value = 0
  return String(Number(value.toPrecision(8)))
}

function arithmetic(input) {
  var source = String(input || "")
  if (!source || !HAS_OPERATOR.test(source)) return null

  var tokens = []
  var position = 0
  while (position < source.length) {
    ARITH_LEXER.lastIndex = position
    var match = ARITH_LEXER.exec(source)
    if (!match) {
      if (TRAILING_WS.test(source.slice(position))) break
      return null
    }
    position = ARITH_LEXER.lastIndex
    tokens.push(match[1] !== undefined ? Number(match[1]) : match[2])
  }
  if (!tokens.length) return null

  var index = 0
  var failed = false
  function fail() { failed = true; return NaN }

  function primary() {
    if (failed || index >= tokens.length) return fail()
    var token = tokens[index++]
    if (token === "(") {
      var value = addSub()
      if (failed || tokens[index++] !== ")") return fail()
      return value
    }
    if (typeof token !== "number" || !isFinite(token)) return fail()
    return token
  }

  function power() {
    var value = primary()
    if (!failed && tokens[index] === "^") {
      index++
      var exp = unary()
      if (!failed) value = Math.pow(value, exp)
    }
    return value
  }

  function unary() {
    if (tokens[index] === "+") { index++; return unary() }
    if (tokens[index] === "-") { index++; return -unary() }
    return power()
  }

  function multiplyDivide() {
    var value = unary()
    while (!failed && (tokens[index] === "*" || tokens[index] === "/")) {
      var operator = tokens[index++]
      var next = unary()
      if (operator === "/" && next === 0) return fail()
      value = operator === "*" ? value * next : value / next
    }
    return value
  }

  function addSub() {
    var value = multiplyDivide()
    while (!failed && (tokens[index] === "+" || tokens[index] === "-")) {
      var operator = tokens[index++]
      var next = multiplyDivide()
      value = operator === "+" ? value + next : value - next
    }
    return value
  }

  var result = addSub()
  if (failed || index !== tokens.length || !isFinite(result)) return null
  var formatted = formatNumber(result)
  return formatted ? { value: formatted, copyText: formatted } : null
}

var units = {}
function registerUnit(names, dimension, value) {
  var entry = dimension === "temperature"
    ? { dimension: dimension, scale: value }
    : { dimension: dimension, factor: value }
  for (var i = 0; i < names.length; i++) units[names[i]] = entry
}

registerUnit(["mm", "millimeter", "millimeters"], "length", 0.001)
registerUnit(["cm", "centimeter", "centimeters"], "length", 0.01)
registerUnit(["m", "meter", "meters", "metre", "metres"], "length", 1)
registerUnit(["km", "kilometer", "kilometers", "kilometre", "kilometres"], "length", 1000)
registerUnit(["in", "inch", "inches"], "length", 0.0254)
registerUnit(["ft", "foot", "feet"], "length", 0.3048)
registerUnit(["yd", "yard", "yards"], "length", 0.9144)
registerUnit(["mi", "mile", "miles"], "length", 1609.344)
registerUnit(["mg"], "mass", 0.001)
registerUnit(["g", "gram", "grams"], "mass", 1)
registerUnit(["kg", "kilogram", "kilograms"], "mass", 1000)
registerUnit(["oz", "ounce", "ounces"], "mass", 28.349523125)
registerUnit(["lb", "lbs", "pound", "pounds"], "mass", 453.59237)
registerUnit(["ml", "milliliter", "milliliters"], "volume", 0.001)
registerUnit(["l", "liter", "liters", "litre", "litres"], "volume", 1)
registerUnit(["cup", "cups"], "volume", 0.2365882365)
registerUnit(["gal", "gallon", "gallons"], "volume", 3.785411784)
registerUnit(["ms", "millisecond", "milliseconds"], "time", 0.001)
registerUnit(["s", "sec", "second", "seconds"], "time", 1)
registerUnit(["min", "minute", "minutes"], "time", 60)
registerUnit(["h", "hr", "hour", "hours"], "time", 3600)
registerUnit(["d", "day", "days"], "time", 86400)
registerUnit(["b", "byte", "bytes"], "data", 1)
registerUnit(["kb"], "data", 1000)
registerUnit(["mb"], "data", 1000000)
registerUnit(["gb"], "data", 1000000000)
registerUnit(["tb"], "data", 1000000000000)
registerUnit(["kib"], "data", 1024)
registerUnit(["mib"], "data", 1048576)
registerUnit(["gib"], "data", 1073741824)
registerUnit(["tib"], "data", 1099511627776)
registerUnit(["c", "°c", "celsius"], "temperature", "c")
registerUnit(["f", "°f", "fahrenheit"], "temperature", "f")
registerUnit(["k", "kelvin"], "temperature", "k")

function toCelsius(value, scale) {
  if (scale === "f") return (value - 32) * 5 / 9
  if (scale === "k") return value - 273.15
  return value
}

function fromCelsius(value, scale) {
  if (scale === "f") return value * 9 / 5 + 32
  if (scale === "k") return value + 273.15
  return value
}

function conversion(input) {
  var match = String(input || "").trim().match(CONV_RE)
  if (!match) return null
  var from = units[match[2].toLowerCase()]
  var to = units[match[3].toLowerCase()]
  var amount = Number(match[1])
  if (!from || !to || from.dimension !== to.dimension || !isFinite(amount)) return null

  var converted = from.dimension === "temperature"
    ? fromCelsius(toCelsius(amount, from.scale), to.scale)
    : amount * from.factor / to.factor
  var value = formatNumber(converted)
  if (!value) return null
  var result = value + " " + match[3]
  return { value: result, copyText: result }
}

function evaluate(input) {
  return conversion(input) || arithmetic(input)
}
