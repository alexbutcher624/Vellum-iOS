import Foundation

/// Offline recursive-descent math parser, scientific evaluator, and linear equation solver.
enum MathEngine {
    static func solve(_ rawInput: String) -> MathEvaluation {
        let normalized = normalize(rawInput)
        guard !normalized.isEmpty else {
            return MathEvaluation(expression: rawInput, resultText: "Enter an equation", steps: [])
        }

        // Check if it's a linear equation in x (e.g., "2x + 5 = 17")
        if normalized.contains("=") && normalized.contains("x") {
            let sides = normalized.split(separator: "=", maxSplits: 1).map(String.init)
            if sides.count == 2 && !sides[1].trimmingCharacters(in: .whitespaces).isEmpty {
                return solveLinearEquation(lhs: sides[0], rhs: sides[1], original: rawInput)
            }
        }

        // Strip trailing '=' if user wrote "12 * 4 ="
        let exprString = normalized.trimmingCharacters(in: CharacterSet(charactersIn: "= "))
        do {
            let value = try evaluateExpression(exprString, xValue: nil)
            let formatted = formatNumber(value)
            return MathEvaluation(
                expression: rawInput.trimmingCharacters(in: .whitespacesAndNewlines),
                resultText: formatted,
                steps: [
                    "Normalized: \(exprString)",
                    "Evaluated result: \(formatted)"
                ]
            )
        } catch {
            return MathEvaluation(
                expression: rawInput,
                resultText: "Could not parse",
                steps: ["Tip: Try 2*(3+4)^2, sqrt(144), sin(30), or 2x + 5 = 17"]
            )
        }
    }

    /// Attempts to clean common OCR artifacts from handwritten math.
    static func cleanOCRMath(_ text: String) -> String {
        var s = text
        s = s.replacingOccurrences(of: "×", with: "*")
        s = s.replacingOccurrences(of: "÷", with: "/")
        s = s.replacingOccurrences(of: "−", with: "-")
        s = s.replacingOccurrences(of: "—", with: "-")
        s = s.replacingOccurrences(of: "√", with: "sqrt")
        s = s.replacingOccurrences(of: "π", with: "pi")
        s = s.replacingOccurrences(of: "²", with: "^2")
        s = s.replacingOccurrences(of: "³", with: "^3")
        s = s.replacingOccurrences(of: "X", with: "x")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalize(_ input: String) -> String {
        var s = cleanOCRMath(input).lowercased()
        s = s.replacingOccurrences(of: " ", with: "")
        s = s.replacingOccurrences(of: ",", with: "")
        // Insert implicit multiplication like 2x -> 2*x, 3(4) -> 3*(4), )x -> )*x
        let chars = Array(s)
        var out = ""
        for i in 0..<chars.count {
            let c = chars[i]
            if i > 0 {
                let prev = chars[i - 1]
                let prevIsNumOrClose = prev.isNumber || prev == ")" || prev == "x"
                let currStartsImplicit = c == "(" || c == "x"
                if prevIsNumOrClose && currStartsImplicit {
                    out.append("*")
                } else if prev == ")" && (c.isNumber || c.isLetter) {
                    out.append("*")
                }
            }
            out.append(c)
        }
        return out
    }

    private static func solveLinearEquation(lhs: String, rhs: String, original: String) -> MathEvaluation {
        do {
            // f(x) = lhs(x) - rhs(x). For linear a*x + b = 0: b = f(0), a = f(1) - f(0)
            let f0 = try evaluateExpression(lhs, xValue: 0) - evaluateExpression(rhs, xValue: 0)
            let f1 = try evaluateExpression(lhs, xValue: 1) - evaluateExpression(rhs, xValue: 1)
            let f2 = try evaluateExpression(lhs, xValue: 2) - evaluateExpression(rhs, xValue: 2)
            let a = f1 - f0
            let a2 = f2 - f1

            // Verify linearity
            if abs(a - a2) > 1e-6 {
                return MathEvaluation(
                    expression: original,
                    resultText: "Non-linear equation",
                    steps: ["Current local solver supports linear equations in x (e.g. 3x - 4 = 11)."]
                )
            }
            guard abs(a) > 1e-12 else {
                let msg = abs(f0) < 1e-9 ? "Infinite solutions" : "No solution"
                return MathEvaluation(expression: original, resultText: msg, steps: ["Coefficient of x is 0."])
            }
            let x = -f0 / a
            let fmtX = formatNumber(x)
            return MathEvaluation(
                expression: original,
                resultText: "x = \(fmtX)",
                steps: [
                    "Move all terms left: \(formatNumber(a))·x + (\(formatNumber(f0))) = 0",
                    "Isolate x: \(formatNumber(a))·x = \(formatNumber(-f0))",
                    "Divide by \(formatNumber(a)): x = \(fmtX)"
                ]
            )
        } catch {
            return MathEvaluation(expression: original, resultText: "Could not solve", steps: [])
        }
    }

    private static func evaluateExpression(_ expr: String, xValue: Double?) throws -> Double {
        var parser = Parser(input: expr, xValue: xValue)
        let result = try parser.parseExpression()
        parser.skipWhitespace()
        if !parser.isAtEnd {
            throw MathError.unexpectedToken
        }
        return result
    }

    private static func formatNumber(_ value: Double) -> String {
        if value.isNaN || value.isInfinite { return "Undefined" }
        if abs(value - value.rounded()) < 1e-9 && abs(value) < 1e14 {
            return String(format: "%.0f", value.rounded())
        }
        let formatter = NumberFormatter()
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    private enum MathError: Error {
        case unexpectedToken
        case divisionByZero
        case invalidFunction
    }

    private struct Parser {
        let chars: [Character]
        var index: Int = 0
        let xValue: Double?

        init(input: String, xValue: Double?) {
            self.chars = Array(input)
            self.xValue = xValue
        }

        var isAtEnd: Bool { index >= chars.count }

        mutating func skipWhitespace() {
            while !isAtEnd && chars[index].isWhitespace {
                index += 1
            }
        }

        mutating func parseExpression() throws -> Double {
            var value = try parseTerm()
            while !isAtEnd {
                let op = chars[index]
                if op == "+" {
                    index += 1
                    value += try parseTerm()
                } else if op == "-" {
                    index += 1
                    value -= try parseTerm()
                } else {
                    break
                }
            }
            return value
        }

        mutating func parseTerm() throws -> Double {
            var value = try parsePower()
            while !isAtEnd {
                let op = chars[index]
                if op == "*" {
                    index += 1
                    value *= try parsePower()
                } else if op == "/" {
                    index += 1
                    let rhs = try parsePower()
                    if abs(rhs) < 1e-15 { throw MathError.divisionByZero }
                    value /= rhs
                } else if op == "%" {
                    index += 1
                    let rhs = try parsePower()
                    value = value.truncatingRemainder(dividingBy: rhs)
                } else {
                    break
                }
            }
            return value
        }

        mutating func parsePower() throws -> Double {
            let base = try parseUnary()
            if !isAtEnd && chars[index] == "^" {
                index += 1
                let exponent = try parsePower()
                return pow(base, exponent)
            }
            return base
        }

        mutating func parseUnary() throws -> Double {
            if !isAtEnd && chars[index] == "-" {
                index += 1
                return -(try parseUnary())
            }
            if !isAtEnd && chars[index] == "+" {
                index += 1
                return try parseUnary()
            }
            return try parsePrimary()
        }

        mutating func parsePrimary() throws -> Double {
            guard !isAtEnd else { throw MathError.unexpectedToken }
            let c = chars[index]
            if c == "(" {
                index += 1
                let val = try parseExpression()
                guard !isAtEnd && chars[index] == ")" else { throw MathError.unexpectedToken }
                index += 1
                return val
            }

            if c.isNumber || c == "." {
                var numStr = ""
                while !isAtEnd && (chars[index].isNumber || chars[index] == ".") {
                    numStr.append(chars[index])
                    index += 1
                }
                guard let val = Double(numStr) else { throw MathError.unexpectedToken }
                return val
            }

            if c.isLetter {
                var ident = ""
                while !isAtEnd && chars[index].isLetter {
                    ident.append(chars[index])
                    index += 1
                }
                if ident == "pi" { return Double.pi }
                if ident == "e" { return M_E }
                if ident == "x", let xVal = xValue { return xVal }

                guard !isAtEnd && chars[index] == "(" else { throw MathError.invalidFunction }
                index += 1
                let arg = try parseExpression()
                guard !isAtEnd && chars[index] == ")" else { throw MathError.unexpectedToken }
                index += 1

                switch ident {
                case "sqrt": return sqrt(arg)
                case "abs": return abs(arg)
                case "sin": return sin(arg * .pi / 180.0)
                case "cos": return cos(arg * .pi / 180.0)
                case "tan": return tan(arg * .pi / 180.0)
                case "ln": return log(arg)
                case "log": return log10(arg)
                case "floor": return floor(arg)
                case "ceil": return ceil(arg)
                case "round": return arg.rounded()
                default: throw MathError.invalidFunction
                }
            }

            throw MathError.unexpectedToken
        }
    }
}
