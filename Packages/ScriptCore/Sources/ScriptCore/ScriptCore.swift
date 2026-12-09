import Foundation

/// Screenplay logic shared by every screen: a line-for-line port of the web app's `SCRIPT` module
/// (index.html). Each function names its JavaScript original so the two can be kept in step.
///
/// String lengths are counted in Characters here and in UTF-16 units in JavaScript. They agree for
/// screenplay text; they can differ for emoji or combining marks, which only nudges a line wrap.
public enum ScriptCore {}
