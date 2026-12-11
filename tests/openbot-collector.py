#!/usr/bin/env python3
"""Read-only SQLite fixture tests for openbot-snapshot; never touches user OpenBot data."""
import importlib.machinery
import json
import sqlite3
import tempfile
from pathlib import Path

project = Path(__file__).resolve().parents[1]
collector = importlib.machinery.SourceFileLoader(
    'openbot_snapshot', str(project / 'plugin/bin/openbot-snapshot')
).load_module()

NOW_MS = 1797006000000  # 2026-12-11T16:20:00Z
RECENT_ISO = '2026-12-11T16:15:00.000Z'
OLD_ISO = '2026-12-11T10:00:00.000Z'


def create_fixture_db(path):
    conn = sqlite3.connect(path)
    conn.executescript("""
        CREATE TABLE projection_agents (
            agent_id TEXT PRIMARY KEY, thread_id TEXT, model TEXT NOT NULL,
            updated_at TEXT, sort_order INTEGER NOT NULL, agent_json TEXT NOT NULL,
            last_event_sequence INTEGER NOT NULL
        );
        CREATE TABLE projection_threads (
            thread_id TEXT PRIMARY KEY, agent_id TEXT NOT NULL, title TEXT NOT NULL,
            active_turn_id TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
            last_event_sequence INTEGER NOT NULL
        );
        CREATE TABLE projection_turns (
            turn_id TEXT PRIMARY KEY, thread_id TEXT NOT NULL, provider_session_id TEXT,
            status TEXT NOT NULL, started_at TEXT NOT NULL, completed_at TEXT,
            last_event_sequence INTEGER NOT NULL
        );
        CREATE TABLE agent_waits (
            wait_id TEXT PRIMARY KEY, agent_id TEXT NOT NULL, request_delivery_id TEXT NOT NULL,
            request_text TEXT NOT NULL, note TEXT NOT NULL, routine_id TEXT,
            created_at TEXT NOT NULL, woken_at TEXT, wake_delivery_id TEXT
        );
        CREATE TABLE projection_routine_runs (
            run_id TEXT PRIMARY KEY, routine_id TEXT NOT NULL, agent_id TEXT NOT NULL,
            trigger_id TEXT, run_kind TEXT NOT NULL, scheduled_for TEXT NOT NULL,
            routine_name TEXT NOT NULL, instruction TEXT NOT NULL, delivery_id TEXT,
            status TEXT NOT NULL, error TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
            last_event_sequence INTEGER NOT NULL
        );
        CREATE TABLE projection_thread_messages (
            thread_id TEXT NOT NULL, message_id TEXT NOT NULL, turn_id TEXT,
            author TEXT NOT NULL, status TEXT NOT NULL, item_type TEXT,
            created_at TEXT NOT NULL, ordinal INTEGER NOT NULL, message_json TEXT NOT NULL,
            last_event_sequence INTEGER NOT NULL, PRIMARY KEY(thread_id, message_id)
        );
        CREATE TABLE projection_thread_reads (
            thread_id TEXT NOT NULL, member_id TEXT NOT NULL, through_message_id TEXT,
            updated_at TEXT NOT NULL, PRIMARY KEY(thread_id, member_id)
        );
        CREATE TABLE workflows (
            workflow_id TEXT PRIMARY KEY, title TEXT NOT NULL, graph_revision INTEGER NOT NULL,
            strokes_json TEXT NOT NULL, next_run_number INTEGER NOT NULL,
            created_at TEXT NOT NULL, updated_at TEXT NOT NULL, paused INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE workflow_runs (
            run_id TEXT PRIMARY KEY, workflow_id TEXT NOT NULL, number INTEGER NOT NULL,
            trigger_node_id TEXT, from_node_id TEXT, source TEXT NOT NULL, scheduled_for TEXT,
            idempotency_key TEXT NOT NULL, graph_revision INTEGER NOT NULL, graph_json TEXT NOT NULL,
            payload TEXT, status TEXT NOT NULL, error TEXT, started_at TEXT NOT NULL,
            ended_at TEXT, updated_at TEXT NOT NULL
        );
    """)
    agents = [
        ('agent-work', 't-work', 'gemini-4-neon', RECENT_ISO, 1,
         json.dumps({'name': 'Pulse\x00\n', 'title': 'System engineer', 'provider': 'antigravity'}), 1),
        ('agent-wait', 't-wait', 'gemini-4-neon', RECENT_ISO, 2,
         json.dumps({'name': 'Codd', 'title': 'Product manager', 'provider': 'antigravity'}), 2),
        ('agent-fail', 't-fail', 'deepseek', RECENT_ISO, 3,
         json.dumps({'name': 'Watch', 'title': 'Monitor', 'provider': 'opencode'}), 3),
        ('agent-unread', 't-unread', 'gemini-4-neon', OLD_ISO, 4,
         json.dumps({'name': 'Skipper', 'title': 'Release manager', 'provider': 'antigravity'}), 4),
        ('agent-idle', 't-idle', 'gemini-4-neon', OLD_ISO, 5,
         json.dumps({'name': 'Atlas', 'title': 'Docs', 'provider': 'antigravity'}), 5),
    ]
    conn.executemany('INSERT INTO projection_agents VALUES (?,?,?,?,?,?,?)', agents)
    conn.executemany('INSERT INTO projection_threads VALUES (?,?,?,?,?,?,?)', [
        ('t-work', 'agent-work', 'Work', 'turn-active', OLD_ISO, RECENT_ISO, 1),
        ('t-wait', 'agent-wait', 'Wait', None, OLD_ISO, RECENT_ISO, 2),
        ('t-fail', 'agent-fail', 'Fail', None, OLD_ISO, RECENT_ISO, 3),
        ('t-unread', 'agent-unread', 'Unread', None, OLD_ISO, OLD_ISO, 4),
        ('t-idle', 'agent-idle', 'Idle', None, OLD_ISO, OLD_ISO, 5),
    ])
    conn.executemany('INSERT INTO projection_turns VALUES (?,?,?,?,?,?,?)', [
        ('turn-fail', 't-fail', None, 'failed', RECENT_ISO, RECENT_ISO, 1),
        ('turn-old', 't-idle', None, 'completed', OLD_ISO, OLD_ISO, 2),
    ])
    conn.execute(
        'INSERT INTO agent_waits VALUES (?,?,?,?,?,?,?,?,?)',
        ('w-1', 'agent-wait', 'd-1', 'SECRET_PROMPT_DO_NOT_LEAK', 'SECRET_NOTE', None, RECENT_ISO, None, None),
    )
    conn.execute(
        'INSERT INTO projection_routine_runs VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
        ('r-1', 'rt-1', 'agent-work', None, 'scheduled', RECENT_ISO, 'Health check', 'SECRET_INSTRUCTION', None, 'running', None, RECENT_ISO, RECENT_ISO, 1),
    )
    conn.executemany('INSERT INTO projection_thread_messages VALUES (?,?,?,?,?,?,?,?,?,?)', [
        ('t-unread', 'm-1', None, 'assistant', 'completed', 'text', OLD_ISO, 1, '{"text":"SECRET_MSG_1"}', 1),
        ('t-unread', 'm-2', None, 'assistant', 'completed', 'text', RECENT_ISO, 2, '{"text":"SECRET_MSG_2"}', 2),
        ('t-unread', 'm-3', None, 'user', 'completed', 'text', RECENT_ISO, 3, '{"text":"SECRET_MSG_3"}', 3),
        ('t-unread', 'm-4', None, 'assistant', 'completed', 'text', RECENT_ISO, 4, '{"text":"SECRET_MSG_4"}', 4),
    ])
    conn.execute('INSERT INTO projection_thread_reads VALUES (?,?,?,?)', ('t-unread', 'member-1', 'm-1', OLD_ISO))
    conn.execute(
        'INSERT INTO workflows VALUES (?,?,?,?,?,?,?,?)',
        ('wf-1', 'Release Pipeline', 1, '[]', 2, OLD_ISO, RECENT_ISO, 0),
    )
    conn.execute(
        'INSERT INTO workflow_runs VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
        ('run-1', 'wf-1', 1, None, None, 'manual', None, 'k-1', 1, '{}', 'SECRET_PAYLOAD', 'approval', None, RECENT_ISO, None, RECENT_ISO),
    )
    conn.commit()
    conn.close()


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    # Missing DB
    missing = collector.snapshot(root, now_ms=NOW_MS)
    assert missing['status'] == 'unavailable' and missing['reason'] == 'not_found'

    # Corrupt DB
    (root / 'openbot.db').write_text('not a sqlite db')
    corrupt = collector.snapshot(root, now_ms=NOW_MS)
    assert corrupt['status'] == 'unavailable'

    # Valid DB + fresh run marker + custom avatar file
    (root / 'openbot.db').unlink()
    create_fixture_db(root / 'openbot.db')
    avatars_dir = root / 'avatars' / 'agents'
    avatars_dir.mkdir(parents=True, exist_ok=True)
    custom_avatar = avatars_dir / 'agent-work.png'
    custom_avatar.write_bytes(b'\x89PNG\r\n\x1a\n')
    (root / 'openbot-run-marker-v1.json').write_text(json.dumps({
        'version': 1, 'appVersion': '0.87.0', 'state': 'running', 'heartbeatAt': NOW_MS - 10000
    }))
    snap = collector.snapshot(root, now_ms=NOW_MS)
    assert snap['status'] == 'connected'
    assert snap['appRunning'] is True
    assert snap['appVersion'] == '0.87.0'

    by_id = {row['id']: row for row in snap['rows']}
    assert by_id['agent-work']['status'] == 'working'
    assert by_id['agent-work']['title'] == 'Pulse'
    assert by_id['agent-work']['activeRoutine'] == 'Health check'
    assert by_id['agent-work']['avatarPath'] == str(custom_avatar.resolve())
    assert by_id['agent-wait']['status'] == 'attention'
    assert by_id['agent-wait']['waiting'] == 1
    assert by_id['agent-fail']['status'] == 'failed'
    assert by_id['agent-unread']['status'] == 'done'
    assert by_id['agent-unread']['unread'] == 2
    assert by_id['agent-idle']['status'] == 'idle'
    assert by_id['workflow:run-1']['status'] == 'attention'
    assert by_id['workflow:run-1']['kind'] == 'workflow'

    # Privacy: never leak message bodies, prompts, instructions, or payloads
    serialized = json.dumps(snap)
    for secret in ('SECRET_PROMPT_DO_NOT_LEAK', 'SECRET_NOTE', 'SECRET_INSTRUCTION', 'SECRET_MSG_', 'SECRET_PAYLOAD'):
        assert secret not in serialized, f'Leaked {secret}'

    # Stale heartbeat marks appRunning False while preserving local snapshot
    (root / 'openbot-run-marker-v1.json').write_text(json.dumps({
        'version': 1, 'appVersion': '0.87.0', 'state': 'running', 'heartbeatAt': NOW_MS - 10 * 60 * 1000
    }))
    stale = collector.snapshot(root, now_ms=NOW_MS)
    assert stale['status'] == 'connected' and stale['appRunning'] is False

print('PASS: OpenBot SQLite snapshot, statuses, unread counts, workflow approvals, and privacy bounds')
