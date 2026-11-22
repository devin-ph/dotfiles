pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The launcher's calculator (Launcher, apps mode). A query that looks like maths (a digit and an
// operator, a function call or a "to" conversion, or anything after "=") goes to qalc
// (libqalculate) once typing pauses, and its answer becomes the first row. qalc also converts
// units and currencies ("5 km to mi"; "to -mi" for a decimal). An answer that only repeats the
// query (a lone number) or comes with an error is no answer.
Singleton {
    id: root
    // The query the answer belongs to; the launcher shows it only while that is still the query.
    property string asked: ""
    property string answer: ""
    property string waiting: ""
    function normal(text: string): string { return text.replace(/\s+/g, "").toLowerCase(); }
    function mathsLike(text: string): bool {
        const q = text.trim();
        return q.startsWith("=") ? q.length > 1 : /\d/.test(q) && /[-+*/^×÷%!()]|\sto\s/.test(q);
    }
    function ask(text: string): void {
        const q = text.trim();
        if (!mathsLike(q)) { pause.stop(); waiting = ""; return; }
        if (q === asked) return;
        waiting = q;
        pause.restart();
    }
    Timer {
        id: pause
        interval: 90
        onTriggered: if (!qalc.running) root.evaluate()
    }
    function evaluate(): void {
        if (!waiting.length) return;
        const q = waiting.replace(/^=\s*/, "");
        qalc.query = waiting;
        waiting = "";
        // A leading minus would read as an option: "-5+3" goes as "0-5+3". -m stops a runaway
        // calculation after a second.
        qalc.command = ["qalc", "-t", "-s", "color 0", "-m", "1000", /^[-−]/.test(q) ? "0" + q : q];
        qalc.running = true;
    }
    Process {
        id: qalc
        property string query: ""
        stdout: StdioCollector { id: out }
        onExited: code => {
            const lines = out.text.split("\n").map(line => line.trim()).filter(line => line.length);
            const result = lines.length ? lines[lines.length - 1] : "";
            const failed = code !== 0 || !result.length;
            root.answer = failed || root.normal(result) === root.normal(query.replace(/^=\s*/, "")) ? "" : result;
            root.asked = query;
            if (root.waiting.length) root.evaluate();
        }
    }
}
