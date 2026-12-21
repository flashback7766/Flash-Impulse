'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')

const source = fs.readFileSync(path.join(__dirname, '../dots/.config/quickshell/flash-impulse/services/ai/toolCalls.js'), 'utf8')
const api = vm.runInContext(
    `${source}\n;({newStream, append, close, validate, history})`,
    vm.createContext({}),
    {filename: 'toolCalls.js'}
)
const {newStream, append, close, validate, history} = api
const plain = value => JSON.parse(JSON.stringify(value))

test('fragmented interleaved calls assemble independently in slot order', () => {
    const state = newStream()
    append(state, [
        {index: 0, id: 'call_a', function: {name: 'read', arguments: '{"path":"a.'}},
        {index: 1, id: 'call_b', function: {name: 'write', arguments: '{"path":"b.txt","text":"h'}},
    ])
    append(state, [{index: 0, function: {arguments: 'txt"}'}}])
    append(state, [{index: 1, id: 'call_b', function: {name: 'write', arguments: 'i"}'}}])
    assert.equal(state.bad, false)
    assert.deepEqual(plain(close(state)), {
        functionCalls: [
            {name: 'read', id: 'call_a', args: {path: 'a.txt'}},
            {name: 'write', id: 'call_b', args: {path: 'b.txt', text: 'hi'}},
        ],
        finished: true,
    })
    assert.equal(state.closed, true)
    assert.deepEqual(plain(state.slots), [])
})

test('mixed same-name reads keep separate ids and arguments', () => {
    const state = newStream()
    append(state, [
        {index: 0, id: 'r1', function: {name: 'read', arguments: '{"path":"src/'}},
        {index: 1, id: 'w1', function: {name: 'write', arguments: '{"path":"out.txt","content":"'}},
        {index: 2, id: 'r2', function: {name: 'read', arguments: '{"path":"docs/'}},
    ])
    append(state, [{id: 'r1', function: {arguments: 'a.js"}'}}])
    append(state, [{index: 2, function: {arguments: 'b.md","limit":5}'}}])
    append(state, [{index: 1, function: {arguments: 'hi"}'}}])
    assert.deepEqual(plain(close(state)), {
        functionCalls: [
            {name: 'read', id: 'r1', args: {path: 'src/a.js'}},
            {name: 'write', id: 'w1', args: {path: 'out.txt', content: 'hi'}},
            {name: 'read', id: 'r2', args: {path: 'docs/b.md', limit: 5}},
        ],
        finished: true,
    })
})

test('missing indexes are only inferred when unambiguous', () => {
    const single = newStream()
    append(single, [{function: {name: 'read', arguments: '{"path":"a"}'}}])
    assert.deepEqual(plain(close(single)), {
        functionCalls: [{name: 'read', id: '', args: {path: 'a'}}],
        finished: true,
    })

    const list = newStream()
    append(list, [
        {function: {name: 'read', arguments: '{"path":"x"}'}},
        {function: {name: 'read', arguments: '{"path":"y"}'}},
    ])
    assert.deepEqual(plain(close(list)), {
        functionCalls: [
            {name: 'read', id: '', args: {path: 'x'}},
            {name: 'read', id: '', args: {path: 'y'}},
        ],
        finished: true,
    })

    const ambiguous = newStream()
    append(ambiguous, [
        {index: 0, id: 'a', function: {name: 'read', arguments: '{"path":"a"}'}},
        {index: 1, id: 'b', function: {name: 'read', arguments: '{"path":"b"}'}},
    ])
    append(ambiguous, [{function: {arguments: '{"path":"c"}'}}])
    assert.equal(ambiguous.bad, true)
    assert.deepEqual(plain(close(ambiguous)), {invalidTool: true})
})

test('late conflicting or malformed fragments poison the whole stream', () => {
    const badFragments = [
        [null],
        [{index: 0, id: 'a', function: {arguments: 123}}],
        [{index: 0, id: 'other'}],
        [{index: 0, function: {name: 'write'}}],
        [{index: 0, function: []}],
        [{index: 0, type: 'text'}],
        [{index: 32, id: 'z', function: {name: 'read', arguments: '{}'}}],
        [{index: -1, id: 'z', function: {name: 'read', arguments: '{}'}}],
        [{index: '0', id: 'z', function: {name: 'read', arguments: '{}'}}],
        'not-an-array',
    ]
    for (const bad of badFragments) {
        const state = newStream()
        append(state, [
            {index: 0, id: 'a', function: {name: 'read', arguments: '{"path":"a"}'}},
            {index: 1, id: 'b', function: {name: 'read', arguments: '{"path":"b"}'}},
        ])
        append(state, bad)
        assert.equal(state.bad, true, JSON.stringify(bad))
        assert.deepEqual(plain(close(state)), {invalidTool: true}, JSON.stringify(bad))
    }
})

test('malformed final JSON is rejected at close without partial results', () => {
    const state = newStream()
    append(state, [
        {index: 0, id: 'a', function: {name: 'read', arguments: '{"path":"ok.txt"}'}},
        {index: 1, id: 'b', function: {name: 'read', arguments: '{"path":'}},
    ])
    assert.equal(state.bad, false)
    assert.deepEqual(plain(close(state)), {invalidTool: true})
    assert.equal(state.closed, true)
})

test('late data after close cannot mutate a finished batch', () => {
    const state = newStream()
    append(state, [{index: 0, id: 'a', function: {name: 'read', arguments: '{"path":"a"}'}}])
    const finished = plain(close(state))
    append(state, [{index: 0, function: {arguments: '{"path":"changed"}'}}])
    assert.equal(state.bad, true)
    assert.deepEqual(finished, {
        functionCalls: [{name: 'read', id: 'a', args: {path: 'a'}}],
        finished: true,
    })
    assert.deepEqual(plain(close(state)), {invalidTool: true})
})

test('close rejects empty streams, missing names, and non-object arguments', () => {
    assert.deepEqual(plain(close(newStream())), {invalidTool: true})
    const events = [
        {index: 0, id: 'a', function: {arguments: '{}'}},
        {index: 0, id: 'a', function: {name: 'read', arguments: '[]'}},
        {index: 0, id: 'a', function: {name: 'read', arguments: 'null'}},
        {index: 0, id: 'a', function: {name: 'read', arguments: '"text"'}},
        {index: 0, id: 'a', function: {name: 'read', arguments: '42'}},
    ]
    for (const event of events) {
        const state = newStream()
        append(state, [event])
        assert.deepEqual(plain(close(state)), {invalidTool: true}, JSON.stringify(event))
    }
})

test('append enforces the call-count and 1 MiB argument limits', () => {
    const atLimit = newStream()
    append(atLimit, Array.from({length: 32}, (_, i) => ({
        index: i, id: 'c' + i, function: {name: 'read', arguments: '{}'},
    })))
    assert.equal(atLimit.bad, false)
    assert.equal(close(atLimit).functionCalls.length, 32)

    const tooMany = newStream()
    append(tooMany, Array.from({length: 33}, (_, i) => ({
        index: i, id: 'c' + i, function: {name: 'read', arguments: '{}'},
    })))
    assert.equal(tooMany.bad, true)
    assert.deepEqual(plain(close(tooMany)), {invalidTool: true})

    const lateOverflow = newStream()
    append(lateOverflow, [{index: 0, id: 'big', function: {name: 'read', arguments: 'x'.repeat(1048576)}}])
    assert.equal(lateOverflow.bad, false)
    append(lateOverflow, [{index: 0, function: {arguments: 'x'}}])
    assert.equal(lateOverflow.bad, true)
    assert.deepEqual(plain(close(lateOverflow)), {invalidTool: true})
})

test('validate normalizes ids and arguments while preserving order', () => {
    assert.deepEqual(plain(validate([
        {name: 'read', args: {path: 'a'}},
        {name: 'read', id: 'explicit', args: {path: 'b'}},
        {name: 'write'},
    ], ['read', 'write'], 't7')), {
        calls: [
            {id: 'call_t7_0', name: 'read', args: {path: 'a'}},
            {id: 'explicit', name: 'read', args: {path: 'b'}},
            {id: 'call_t7_2', name: 'write', args: {}},
        ],
    })

    const boundary = validate(Array.from({length: 32}, (_, i) => ({
        name: 'read', id: i === 0 ? 'x'.repeat(512) : undefined,
    })), ['read'], 'p')
    assert.equal(boundary.calls.length, 32)
    assert.equal(boundary.calls[0].id, 'x'.repeat(512))
    assert.equal(boundary.calls[31].id, 'call_p_31')
})

test('validate rejects invalid calls, duplicate ids, and disallowed tools', () => {
    const invalid = [
        [],
        [null],
        [{name: ''}],
        [{name: 'read', args: []}],
        [{name: 'read', args: null}],
        [{name: 'read', args: 'x'}],
        [{name: 'read', id: 7}],
        [{name: 'read', id: 'same'}, {name: 'read', id: 'same'}],
        [{name: 'read', id: 'call_p_1'}, {name: 'read'}],
        [{name: 'read', id: 'has space'}],
        [{name: 'read', id: 'line\nbreak'}],
        [{name: 'read', id: 'x'.repeat(513)}],
        Array.from({length: 33}, () => ({name: 'read'})),
    ]
    for (const calls of invalid) {
        assert.deepEqual(plain(validate(calls, ['read'], 'p')), {invalid: true}, JSON.stringify(calls))
    }
    assert.deepEqual(plain(validate(
        [{name: 'read'}, {name: 'shell'}], ['read'], 'p'
    )), {disabled: true})
})

test('history replays complete mixed multi-call turns and drops UI-only rows', () => {
    const q = {role: 'user', content: 'compare both'}
    const call = {
        role: 'assistant',
        functionName: 'read',
        functionCalls: [
            {id: 'r1', name: 'read', args: {path: 'a.js'}},
            {id: 'r2', name: 'read', args: {path: 'b.md'}},
            {id: 'w1', name: 'write', args: {path: 'out.txt'}},
        ],
    }
    const a = {role: 'user', functionName: 'read', toolCallId: 'r1', content: 'A'}
    const b = {role: 'user', functionName: 'read', toolCallId: 'r2', content: 'B'}
    const w = {role: 'user', functionName: 'write', toolCallId: 'w1', content: 'W'}
    const end = {role: 'assistant', content: 'done'}
    const ui = {role: 'interface', content: 'progress'}
    const detail = {role: 'user', functionName: 'read', toolCallId: 'r1', content: 'A UI only', toolDetail: true}

    assert.deepEqual(
        plain(history([q, ui, call, a, ui, detail, b, w, end, null])),
        plain([q, call, a, b, w, end])
    )
})

test('history rejects reversed same-name replies instead of rebinding them', () => {
    const q = {role: 'user', content: 'read both'}
    const call = {
        role: 'assistant',
        functionName: 'read',
        rawContent: 'Reading both.',
        functionCalls: [
            {id: 'r1', name: 'read', args: {path: 'a'}},
            {id: 'r2', name: 'read', args: {path: 'b'}},
        ],
    }
    const second = {role: 'user', functionName: 'read', toolCallId: 'r2', content: 'B'}
    const first = {role: 'user', functionName: 'read', toolCallId: 'r1', content: 'A'}
    const end = {role: 'assistant', content: 'done'}

    assert.deepEqual(
        plain(history([q, call, second, first, end])),
        plain([q, {role: 'assistant', rawContent: 'Reading both.'}, end])
    )
})

test('history requires tool ids for every reply in a multi-call turn', () => {
    const call = {
        role: 'assistant',
        functionName: 'read',
        functionCalls: [
            {id: 'r1', name: 'read', args: {path: 'a'}},
            {id: 'r2', name: 'read', args: {path: 'b'}},
        ],
    }
    const withId = {role: 'user', functionName: 'read', toolCallId: 'r1', content: 'A'}
    const withoutId = {role: 'user', functionName: 'read', content: 'B'}
    assert.deepEqual(plain(history([call, withId, withoutId])), [])
})

test('history accepts an unambiguous single call and checks explicit ids', () => {
    const legacyCall = {role: 'assistant', functionName: 'read', functionCall: {name: 'read', args: {path: 'a'}}}
    const legacyReply = {role: 'user', functionName: 'read', content: 'A'}
    assert.deepEqual(plain(history([legacyCall, legacyReply])), plain([legacyCall, legacyReply]))

    const callWithId = {role: 'assistant', functionName: 'read', functionCall: {id: 'r1', name: 'read'}}
    const matching = {role: 'user', functionName: 'read', toolCallId: 'r1', content: 'A'}
    assert.deepEqual(plain(history([callWithId, matching])), plain([callWithId, matching]))

    const wrong = {role: 'user', functionName: 'read', toolCallId: 'r2', content: 'B'}
    assert.deepEqual(plain(history([callWithId, wrong])), [])
})

test('history drops truncated tool turns but keeps later normal messages', () => {
    const q = {role: 'user', content: 'Q1'}
    const call = {
        role: 'assistant',
        functionName: 'read',
        functionCalls: [
            {id: 'r1', name: 'read', args: {path: 'a'}},
            {id: 'r2', name: 'read', args: {path: 'b'}},
        ],
    }
    const partial = {role: 'user', functionName: 'read', toolCallId: 'r1', content: 'A'}
    const nextUser = {role: 'user', content: 'never mind'}
    const nextAssistant = {role: 'assistant', content: 'ok'}

    assert.deepEqual(
        plain(history([q, call, partial, nextUser, nextAssistant])),
        plain([q, nextUser, nextAssistant])
    )

    const raw = {
        role: 'assistant',
        functionName: 'read',
        rawContent: 'I will read both.',
        functionCalls: call.functionCalls,
    }
    assert.deepEqual(
        plain(history([q, raw, partial])),
        plain([q, {role: 'assistant', rawContent: 'I will read both.'}])
    )
})

test('history omits orphan same-name tool replies', () => {
    const call = {role: 'assistant', functionName: 'read', functionCall: {id: 'r1', name: 'read'}}
    const reply = {role: 'user', functionName: 'read', toolCallId: 'r1', content: 'A'}
    const orphan = {role: 'user', functionName: 'read', toolCallId: 'r2', content: 'stale'}
    assert.deepEqual(plain(history([call, reply, orphan])), plain([call, reply]))
})
