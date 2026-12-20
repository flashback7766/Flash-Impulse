// Start at local noon so a daylight saving change cannot repeat or skip
// a cell. Date carries day zero and negative days into the previous month.
function getCalendarLayout(date, today, weekStart = 1) {
    const year = date.getFullYear()
    const month = date.getMonth()
    const first = (new Date(year, month, 1, 12).getDay() + 7 - weekStart) % 7
    return Array.from({length: 6}, (_, row) => Array.from({length: 7}, (_, column) => {
        const cell = new Date(year, month, 1 - first + row * 7 + column, 12)
        const offset = cell.getFullYear() * 12 + cell.getMonth() - (year * 12 + month)
        return {
            date: cell,
            day: cell.getDate(),
            offset: offset,
            today: offset ? -1 : cell.toDateString() === today.toDateString() ? 1 : 0
        }
    }))
}
