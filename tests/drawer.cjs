const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const drawer = {}
vm.runInNewContext(fs.readFileSync("dots/.config/quickshell/flash-impulse/modules/ii/overview/drawer.js", "utf8"), drawer)
const plain = x => JSON.parse(JSON.stringify(x))
const app = (id, name, genericName = "", keywords = []) => ({ id, name, genericName, keywords })
const input = [
    app("fox.desktop", "Firefox", "Web Browser", ["mozilla", "internet"]),
    app("vsc", "Visual Studio Code", "Editor"),
    app("term", "Terminal", "Shell", ["console"]),
    app("cafe", "Café"),
    app("mail", "Почта"),
    { ...app("hidden", "Firefox"), noDisplay: true }
]
const pins = ["term", "gone", "vsc.desktop"]
const apps = drawer.catalog(input, pins)
const results = query => plain(drawer.search(apps, query).map(x => x.id))
assert.equal(apps.length, 5)
assert.deepEqual(results(" ").slice(0, 2), ["term", "vsc"])
for (const query of ["FIREFOX", "ашкуащч", "  Mozilla ", "WEB BRO", "fox"]) assert.deepEqual(results(query), ["fox"])
assert.deepEqual(results("Почта"), ["mail"])
assert.deepEqual(results("cafe"), ["cafe"])
assert.deepEqual(results("vsco"), ["vsc"])
assert.deepEqual(results("unrelated"), [])

// JsonAdapter lists have a length and indexed access, but aren't JS Arrays.
const board = drawer.arrange(apps, pins, [{ name: "Read", apps: {0:"fox", 1:"mail", 2:"missing", length:3} }, "mail", "cafe", "term"])
const ids = b => plain(b.tiles.flatMap(t => t.members ? t.members.map(m => m.id) : t.id))
assert.deepEqual(ids(board), ["term", "vsc", "fox", "mail", "cafe"])
assert.equal(board.tiles[2].name, "Read")
const drop = (from, to, mode) => drawer.move(board, pins, from, to, mode, "Folder")
assert.equal(drop(2, 0, "group"), null)
assert.equal(drop(1, 1, "before"), null)
assert.deepEqual(plain(drop(3, 2, "group").layout[0].apps), ["fox", "mail", "missing", "cafe"])
assert.deepEqual(plain(drop(0, 1, "group").pins), ["gone"])
assert.deepEqual(plain(drop(0, 1, "group").layout[0]), { name:"Folder", apps:["vsc","term"] })
assert.deepEqual(plain(drop(3, 1, "before").pins), ["term", "gone", "cafe", "vsc"])
const change = (action, val) => plain(drawer.editFolder(board, board.tiles[2], action, val))
assert.equal(change("rename", " Work ")[0].name, "Work")
assert.equal(change("rename", " ")[0].name, "Read")
assert.deepEqual(change("dissolve"), ["fox","mail","missing","cafe"])
assert.deepEqual(change("extract", "fox"), [{name:"Read", apps:["mail","missing"]}, "fox", "cafe"])
assert.equal(board.tiles[2].name, "Read")
for (let i = 0; i < board.tiles.length; ++i) {
    for (let j = -1; j < board.tiles.length; ++j) {
        for (const mode of ["before", "after", "group"]) {
            const moved = drop(i, j, mode)
            if (!moved) continue
            const restored = drawer.arrange(apps, moved.pins, plain(moved.layout))
            assert.deepEqual(ids(restored).sort(), ids(board).sort())
            assert.ok(JSON.stringify(restored.slots).includes("missing"))
        }
    }
}

const suite = drawer.catalog([app("a", "Example One"), app("b", "Example Two"), app("c", "Example Three")], [])
const auto = drawer.arrange(suite, [], [])
assert.equal(auto.tiles[0].name, "Example")
const separate = drawer.editFolder(auto, auto.tiles[0], "dissolve")
assert.equal(drawer.arrange(suite, [], separate).tiles.length, 3)
assert.equal(drawer.arrange(suite, ["a"], []).tiles.length, 3)
