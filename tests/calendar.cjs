// Exercise the same local-date helper that Quickshell loads in the sidebar.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')
const file = path.resolve(__dirname,
    '../dots/.config/quickshell/flash-impulse/modules/ii/sidebarRight/calendar/calendar_layout.js')
const layout = vm.runInNewContext(fs.readFileSync(file, 'utf8') + '\ngetCalendarLayout')

for (const year of [2023, 2024, 2026, 2100]) {
    for (let month = 0; month < 12; month++) {
        const last = new Date(year, month + 1, 0, 23)
        for (const start of [0, 1, 6]) {
            const cells = layout(last, last, start).flat()
            assert.equal(cells.length, 42)
            assert.equal(cells[0].date.getDay(), start)
            assert.equal(cells.filter(c => c.offset === 0).length, last.getDate())
            assert.equal(cells.filter(c => c.today === 1).length, 1)
            const expected = new Date(year, month, 1, 12)
            while (expected.getDay() !== start) expected.setDate(expected.getDate() - 1)
            for (const c of cells) {
                assert.equal(c.date.getTime(), expected.getTime())
                assert.equal(c.day, expected.getDate())
                const offset = expected.getMonth() === month ? 0 : expected < last ? -1 : 1
                assert.equal(c.offset, offset)
                assert.equal(c.today, offset ? -1 : Number(c.day === last.getDate()))
                expected.setDate(expected.getDate() + 1)
            }
        }
    }
}
