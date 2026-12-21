const a = s.replace(/`([^`]+)`/g, '<code>$1</code>');
// HIT after a regex with backticks
const b = x / 2 / y;
const c = s.split(/[/"]/); // HIT after a regex with a class
const url = "http://x"; // HIT after a URL
const d = `t ${a} u`; // HIT after a template
function f() { return /'/.test(s); } // HIT after a returned regex
/* HIT block */
