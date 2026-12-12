from session import ensure
ensure()
import importlib.util
import importlib.machinery
import json
import io
import os
from contextlib import closing
from urllib.error import HTTPError
import tempfile
import unittest
from pathlib import Path
import time
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
LOADER = importlib.machinery.SourceFileLoader("agent_limits", str(ROOT / "plugin/bin/agent-limits-sync"))
SPEC = importlib.util.spec_from_loader("agent_limits", LOADER)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class ProviderParsingTests(unittest.TestCase):
    def test_model_periods_are_bounded_merged_and_published(self):
        now = MODULE.dt.datetime.now().replace(hour=12)
        ledger = MODULE.empty_harness_ledger()
        metrics = MODULE.metrics_from_usage({"inputTokens": 100}, requests=1)
        MODULE.add_turn(ledger, "test-model", metrics, now, {"test-model": {"input": 2}})
        old = MODULE.empty_harness_ledger()
        MODULE.add_turn(old, "old-model", MODULE.metrics_from_usage({"inputTokens": 900}), now - MODULE.dt.timedelta(days=40), {})
        MODULE.merge_ledger(ledger, old)
        provider = MODULE.empty_provider("codex")
        MODULE.apply_ledger(provider, ledger)
        today = now.date().isoformat()
        self.assertEqual(list(provider["modelDays"]), [today])
        self.assertEqual(provider["modelDays"][today][0]["tokens"], 100)
        self.assertEqual(provider["modelHours"]["12"][0]["name"], "test-model")
        self.assertEqual(provider["total"]["tokens"], 1000)
        self.assertEqual(provider["usageDay"], today)

    def test_opencode_percent_and_exhaustion_status(self):
        payload = {"usage": {"rolling": {"status": "rate-limited", "percent": 99, "resetsAt": "2026-10-24T18:00:00Z"},
                             "weekly": {"status": "ok", "percent": 42, "resetsAt": None}}}
        with patch.object(MODULE, "request_json", return_value=payload):
            limits, plan = MODULE.collect_opencode("secret")
        self.assertEqual(plan, "Go")
        self.assertEqual(limits[0]["percent"], 99)
        self.assertTrue(limits[0]["exhausted"])
        self.assertEqual(limits[1]["remaining"], 58)
        self.assertNotIn("monthly", [item["label"] for item in limits])

    def test_zai_credit_windows_are_mapped_by_window_not_order(self):
        payload = {"success": True, "data": {"level": "pro", "limits": [
            {"type": "CREDIT_LIMIT", "unit": 6, "number": 1, "usage": 10000, "currentValue": 5207,
             "remaining": 4793, "percentage": 52, "nextResetTime": 1788784466996},
            {"type": "CREDIT_LIMIT", "unit": 3, "number": 5, "usage": 2000, "currentValue": 402,
             "remaining": 1598, "percentage": 20, "nextResetTime": 1788351145586},
            {"type": "UNKNOWN", "unit": 9, "number": 9, "percentage": 90}
        ]}}
        with patch.object(MODULE, "request_json", return_value=payload):
            limits, plan = MODULE.collect_zai("secret", "global")
        self.assertEqual(plan, "pro")
        self.assertEqual([item["label"] for item in limits], ["Weekly (7-day)", "Session (5-hour)"])
        self.assertEqual(limits[0]["unit"], "credits")
        self.assertEqual(len(limits), 2)

    def test_zai_http_200_business_failure_is_not_zero_usage(self):
        with patch.object(MODULE, "request_json", return_value={"success": False, "code": 1001}):
            with self.assertRaises(MODULE.SyncError):
                MODULE.collect_zai("secret", "global")

    def test_deepseek_preserves_currency_and_decimal_strings(self):
        payload = {"is_available": True, "balance_infos": [
            {"currency": "USD", "total_balance": "10.01", "granted_balance": "0.01", "topped_up_balance": "10.00"},
            {"currency": "CNY", "total_balance": "20.00", "granted_balance": "0.00", "topped_up_balance": "20.00"}
        ]}
        with patch.object(MODULE, "request_json", return_value=payload):
            balances, available = MODULE.collect_deepseek("secret")
        self.assertTrue(available)
        self.assertEqual(balances[0]["total"], "10.01")
        self.assertEqual(balances[1]["currency"], "CNY")

    def test_unknown_model_is_unpriced(self):
        usage = {"inputTokens": 1000, "outputTokens": 1000}
        self.assertEqual(MODULE.price_model("new-model", usage, {}), -1)

    def test_pricing_includes_cache_components(self):
        usage = {"inputTokens": 1_000_000, "outputTokens": 1_000_000,
                 "cacheReadInputTokens": 1_000_000, "cacheCreationInputTokens": 1_000_000}
        rates = {"model": {"input": 1, "output": 2, "cacheRead": 0.1, "cacheWrite": 1.25}}
        self.assertAlmostEqual(MODULE.price_model("model", usage, rates), 4.35)



class CredentialTests(unittest.TestCase):
    @staticmethod
    def _bws(secrets, fail_get=()):
        """Stand-in for the bws CLI: list ids, then serve secret get by id."""

        def run(argv, **kwargs):
            class Result:
                returncode = 0
                stderr = ""

            result = Result()
            if argv[1:3] == ["secret", "list"]:
                result.stdout = json.dumps({"data": [
                    {"key": key, "id": f"id-{key}"} for key in secrets
                ]})
                return result
            name = str(argv[3])[3:]
            if name in fail_get:
                result.returncode = 2
                result.stdout = ""
                return result
            result.stdout = json.dumps({"value": secrets[name]})
            return result

        return run

    def test_missing_secret_only_blames_its_own_provider(self):
        env = {"BWS_ACCESS_TOKEN": "token"}
        fake = self._bws({"ZAI_API_KEY": "zai-value", "DEEPSEEK_API_KEY": "deep-value"})
        with patch.dict(MODULE.os.environ, env, clear=False), \
                patch.object(MODULE, "bws_environment", return_value={}), \
                patch.object(MODULE, "subprocess") as subprocess:
            subprocess.run.side_effect = fake
            subprocess.TimeoutExpired = TimeoutError
            found, errors = MODULE.fetch_bws_keys({
                "opencode-go": ("OPENCODE_GO_API_KEY", "READ_ONLY_OPENCODE_API_KEY"),
                "zai": ("ZAI_API_KEY",),
                "deepseek": ("DEEPSEEK_API_KEY",),
            })
        self.assertEqual(errors, {"opencode-go": "secret OPENCODE_GO_API_KEY was not found in Bitwarden"})
        self.assertEqual(found["zai"], ("ZAI_API_KEY", "zai-value"))
        self.assertEqual(found["deepseek"], ("DEEPSEEK_API_KEY", "deep-value"))

    def test_alias_secret_name_is_accepted(self):
        fake = self._bws({"READ_ONLY_OPENCODE_API_KEY": "go-value"})
        with patch.dict(MODULE.os.environ, {"BWS_ACCESS_TOKEN": "token"}, clear=False), \
                patch.object(MODULE, "bws_environment", return_value={}), \
                patch.object(MODULE, "subprocess") as subprocess:
            subprocess.run.side_effect = fake
            subprocess.TimeoutExpired = TimeoutError
            found, errors = MODULE.fetch_bws_keys({
                "opencode-go": MODULE.secret_names({"providers": {"opencode-go": {}}}, "opencode-go"),
            })
        self.assertEqual(errors, {})
        self.assertEqual(found["opencode-go"], ("READ_ONLY_OPENCODE_API_KEY", "go-value"))

    def test_unreadable_secret_does_not_drop_other_secrets(self):
        fake = self._bws({"ZAI_API_KEY": "zai-value", "DEEPSEEK_API_KEY": "deep-value"}, fail_get=("ZAI_API_KEY",))
        with patch.dict(MODULE.os.environ, {"BWS_ACCESS_TOKEN": "token"}, clear=False), \
                patch.object(MODULE, "bws_environment", return_value={}), \
                patch.object(MODULE, "subprocess") as subprocess:
            subprocess.run.side_effect = fake
            subprocess.TimeoutExpired = TimeoutError
            found, errors = MODULE.fetch_bws_keys({
                "zai": ("ZAI_API_KEY",), "deepseek": ("DEEPSEEK_API_KEY",),
            })
        self.assertEqual(list(errors), ["zai"])
        self.assertEqual(found, {"deepseek": ("DEEPSEEK_API_KEY", "deep-value")})

    def test_secret_names_put_the_configured_key_first(self):
        config = {"providers": {"zai": {"secretKey": "MY_ZAI"}}}
        self.assertEqual(MODULE.secret_names(config, "zai")[0], "MY_ZAI")
        self.assertIn("ZAI_API_KEY", MODULE.secret_names(config, "zai"))
        self.assertEqual(len(MODULE.secret_names(config, "zai")), len(set(MODULE.secret_names(config, "zai"))))


class NativePricingTests(unittest.TestCase):
    """Native agent records carry daily token totals only, so day and week cost
    must be estimated from the all-time model aggregate instead of staying zero."""

    def _provider(self, record):
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "claude.json").write_text(json.dumps(record))
            with patch.object(MODULE, "AGENT_RECORDS", Path(tmp)):
                return MODULE.native_provider("claude", {"pricing": {
                    "claude-sonnet-5-5": {"input": 2, "output": 10, "cacheRead": 0.1, "cacheWrite": 2.5}}})

    def test_days_and_today_carry_estimated_cost(self):
        today = MODULE.dt.date.today().isoformat()
        yesterday = (MODULE.dt.date.today() - MODULE.dt.timedelta(days=1)).isoformat()
        provider = self._provider({
            "tierLabel": "Pro", "limitsFetchedAt": 1, "totalPrompts": 10, "totalSessions": 2,
            "recentDays": [{"date": yesterday, "messageCount": 1_000_000}, {"date": today, "messageCount": 1_000_000}],
            "modelUsage": {"claude-sonnet-5-5": {"inputTokens": 1_000_000, "outputTokens": 1_000_000}},
            "todayTotalTokens": 1_000_000, "todayPrompts": 4, "todaySessions": 1})
        self.assertTrue(provider["week"]["priced"])
        self.assertGreater(provider["week"]["cost"], 0)
        self.assertTrue(provider["today"]["priced"])
        self.assertGreater(provider["today"]["cost"], 0)
        self.assertEqual(provider["today"]["requests"], 4)
        # All-time cost stays the exact model aggregate, not the day estimate.
        self.assertAlmostEqual(provider["total"]["cost"], 12.0, places=6)

    def test_unpriced_models_keep_days_unpriced(self):
        today = MODULE.dt.date.today().isoformat()
        provider = self._provider({
            "tierLabel": "Pro", "limitsFetchedAt": 1, "totalPrompts": 1, "totalSessions": 1,
            "recentDays": [{"date": today, "messageCount": 500}],
            "modelUsage": {"some-unlisted-model": {"inputTokens": 500}},
            "todayTotalTokens": 500, "todayPrompts": 1, "todaySessions": 1})
        self.assertFalse(provider["week"]["priced"])
        self.assertFalse(provider["today"]["priced"])



class WindowRolloverTests(unittest.TestCase):
    """A recorded window that already reset must not keep reporting last period."""

    def _provider(self, label, percent, resets_at):
        provider = MODULE.empty_provider("claude")
        provider["limits"].append({"label": label, "percent": percent, "remaining": 100 - percent,
                                   "resetsAt": resets_at, "exhausted": percent >= 100})
        return provider

    def test_passed_weekly_window_rolls_forward_a_week(self):
        now = MODULE.dt.datetime(2026, 10, 25, 4, 0, tzinfo=MODULE.dt.timezone.utc)
        provider = self._provider("Weekly (7-day)", 96.0, "2026-10-24T17:00:00+00:00")
        MODULE.roll_expired_limits(provider, now)
        limit = provider["limits"][0]
        self.assertEqual(limit["percent"], 0.0)
        self.assertEqual(limit["remaining"], 100.0)
        self.assertFalse(limit["exhausted"])
        self.assertEqual(MODULE.parse_moment(limit["resetsAt"]), MODULE.dt.datetime(2026, 10, 31, 17, 0, tzinfo=MODULE.dt.timezone.utc))
        self.assertEqual(limit["rolledWindows"], 1)

    def test_passed_session_window_rolls_forward_five_hours(self):
        now = MODULE.dt.datetime(2026, 10, 25, 4, 0, tzinfo=MODULE.dt.timezone.utc)
        provider = self._provider("Session (5-hour)", 100.0, "2026-10-25T01:30:00Z")
        MODULE.roll_expired_limits(provider, now)
        limit = provider["limits"][0]
        self.assertEqual(limit["percent"], 0.0)
        self.assertEqual(MODULE.parse_moment(limit["resetsAt"]), now + MODULE.dt.timedelta(hours=2, minutes=30))

    def test_multiple_periods_are_skipped_at_once(self):
        now = MODULE.dt.datetime(2026, 10, 25, 4, 0, tzinfo=MODULE.dt.timezone.utc)
        provider = self._provider("Monthly", 40.0, "2026-08-01T00:00:00Z")
        MODULE.roll_expired_limits(provider, now)
        limit = provider["limits"][0]
        self.assertEqual(MODULE.parse_moment(limit["resetsAt"]), MODULE.dt.datetime(2026, 10, 30, tzinfo=MODULE.dt.timezone.utc))
        self.assertEqual(limit["rolledWindows"], 3)

    def test_future_window_is_left_alone(self):
        now = MODULE.dt.datetime(2026, 10, 25, 4, 0, tzinfo=MODULE.dt.timezone.utc)
        provider = self._provider("Weekly (7-day)", 96.0, "2026-10-31T02:56:59+00:00")
        MODULE.roll_expired_limits(provider, now)
        limit = provider["limits"][0]
        self.assertEqual(limit["percent"], 96.0)
        self.assertEqual(limit["resetsAt"], "2026-10-31T02:56:59+00:00")
        self.assertNotIn("rolledWindows", limit)

    def test_unknown_period_clears_the_reset_instead_of_guessing(self):
        now = MODULE.dt.datetime(2026, 10, 25, 4, 0, tzinfo=MODULE.dt.timezone.utc)
        provider = self._provider("Credits", 100.0, "2026-10-01T00:00:00Z")
        MODULE.roll_expired_limits(provider, now)
        limit = provider["limits"][0]
        self.assertEqual(limit["percent"], 0.0)
        self.assertEqual(limit["resetsAt"], "")

    def test_empty_reset_is_not_a_window(self):
        now = MODULE.dt.datetime(2026, 10, 25, 4, 0, tzinfo=MODULE.dt.timezone.utc)
        provider = self._provider("Session (5-hour)", 0.0, "")
        MODULE.roll_expired_limits(provider, now)
        self.assertEqual(provider["limits"][0]["resetsAt"], "")


class PiLedgerTests(unittest.TestCase):
    """DeepSeek publishes no usage API, so its requests and spend come from the
    harness session logs that made the calls."""

    def _ledger(self, turns, pricing=None):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name, lines in turns.items():
                (root / name).write_text("\n".join(json.dumps(line) for line in lines) + "\n")
            with patch.object(MODULE, "PI_SESSIONS", root):
                return MODULE.pi_ledger({"pricing": pricing or {}})

    def _turn(self, timestamp, provider="deepseek", model="deepseek-flash", tokens=1000, cost=None, **usage):
        entry = {"input": tokens, "output": 0, "cacheRead": 0, "cacheWrite": 0, "totalTokens": tokens}
        if cost is not None:
            entry["cost"] = {"total": cost}
        entry.update(usage)
        return {"type": "message", "timestamp": timestamp,
                "message": {"role": "assistant", "provider": provider, "model": model, "usage": entry}}

    def test_recorded_cost_and_tokens_are_attributed(self):
        ledger = self._ledger({"s1.jsonl": [self._turn("2026-10-24T10:00:00.000Z", tokens=2000, cost=0.5)]})
        deepseek = ledger["deepseek"]
        self.assertEqual(deepseek["total"]["tokens"], 2000)
        self.assertEqual(deepseek["total"]["requests"], 1)
        self.assertEqual(deepseek["total"]["sessions"], 1)
        self.assertTrue(deepseek["total"]["priced"])
        self.assertAlmostEqual(deepseek["total"]["cost"], 0.5, places=6)
        self.assertEqual(list(deepseek["models"]), ["deepseek-flash"])

    def test_unpriced_turn_falls_back_to_the_pricing_table(self):
        ledger = self._ledger(
            {"s1.jsonl": [self._turn("2026-10-24T10:00:00.000Z", model="deepseek-v4-pro", tokens=1000)]},
            pricing={"deepseek-v4-pro": {"input": 1, "output": 2, "cacheRead": 0.1, "cacheWrite": 1}})
        self.assertTrue(ledger["deepseek"]["total"]["priced"])
        self.assertAlmostEqual(ledger["deepseek"]["total"]["cost"], 0.001, places=9)

    def test_unknown_model_stays_unpriced(self):
        ledger = self._ledger({"s1.jsonl": [self._turn("2026-10-24T10:00:00.000Z", model="mystery-model")]})
        self.assertFalse(ledger["deepseek"]["total"]["priced"])

    def test_shared_proxy_and_subscription_harnesses_are_ignored(self):
        ledger = self._ledger({"s1.jsonl": [
            self._turn("2026-10-24T10:00:00.000Z", provider="litellm", model="deepseek-v4-flash-vision-exp", cost=9.0),
            self._turn("2026-10-24T11:00:00.000Z", provider="claude-bridge", model="claude-opus-5-5", cost=9.0),
            self._turn("2026-10-24T12:00:00.000Z", provider="openai-codex", model="gpt-6-luna", cost=9.0),
        ]})
        for provider_id in ("deepseek", "zai", "opencode-go"):
            self.assertEqual(ledger[provider_id]["total"]["requests"], 0)
            self.assertEqual(ledger[provider_id]["total"]["cost"], 0)

    def test_zai_plan_usage_is_attributed_from_pi(self):
        ledger = self._ledger({"s1.jsonl": [self._turn("2026-10-24T10:00:00.000Z", provider="zai", model="glm-5.3", cost=0.25)]})
        self.assertEqual(ledger["zai"]["total"]["requests"], 1)
        self.assertAlmostEqual(ledger["zai"]["total"]["cost"], 0.25, places=6)
        self.assertEqual(ledger["deepseek"]["total"]["requests"], 0)

    def test_empty_turns_are_not_requests(self):
        ledger = self._ledger({"s1.jsonl": [{"type": "message", "timestamp": "2026-10-24T10:00:00.000Z",
                                             "message": {"role": "assistant", "provider": "deepseek",
                                                         "model": "deepseek-flash", "usage": {"totalTokens": 0}}}]})
        self.assertEqual(ledger["deepseek"]["total"]["requests"], 0)





class ClaudeLimitsTests(unittest.TestCase):
    def test_payload_percentages_are_percent_scaled(self):
        payload = {"five_hour": {"utilization": 37.0, "resets_at": "2026-10-25T12:00:00Z"},
                   "seven_day": {"utilization": 96.0, "resets_at": "2026-10-31T17:00:00Z"}}
        limits = MODULE.claude_limits(payload)
        self.assertEqual([item["label"] for item in limits], ["Session (5-hour)", "Weekly (7-day)"])
        self.assertAlmostEqual(limits[0]["percent"], 37.0)
        self.assertAlmostEqual(limits[1]["remaining"], 4.0)

    def test_fractional_payload_is_read_as_fractions(self):
        # No value reaches 1, so the payload is fractional: 0.96 is 96%.
        payload = {"five_hour": {"utilization": 0.37}, "seven_day": {"utilization": 0.96}}
        limits = MODULE.claude_limits(payload)
        self.assertAlmostEqual(limits[0]["percent"], 37.0)
        self.assertAlmostEqual(limits[1]["percent"], 96.0)
        self.assertEqual(limits[1]["remaining"], 4.0)

    def test_unit_payload_is_percent_scaled(self):
        # Any value at or above 1 settles the convention for the whole payload,
        # so this is 1% and 0.5%, matching Anthropic's own reading.
        payload = {"five_hour": {"utilization": 1.0}, "seven_day": {"utilization": 0.5}}
        limits = MODULE.claude_limits(payload)
        self.assertAlmostEqual(limits[0]["percent"], 1.0)
        self.assertFalse(limits[0]["exhausted"])
        self.assertAlmostEqual(limits[1]["percent"], 0.5)

    def test_scoped_model_window_is_its_own_row(self):
        payload = {"seven_day": {"utilization": 20},
                   "limits": [{"kind": "weekly_scoped", "percent": 88,
                               "resets_at": "2026-10-31T17:00:00Z",
                               "scope": {"model": {"display_name": "Opus 5"}}}]}
        limits = MODULE.claude_limits(payload)
        self.assertEqual([item["label"] for item in limits], ["Weekly (7-day)", "Opus 5 Weekly"])
        self.assertAlmostEqual(limits[1]["percent"], 88.0)
        self.assertEqual(MODULE.window_period("Opus 5 Weekly").days, 7)

    def test_oauth_apps_weekly_window_wins_over_the_plain_one(self):
        payload = {"seven_day": {"utilization": 10}, "seven_day_oauth_apps": {"utilization": 70}}
        limits = MODULE.claude_limits(payload)
        self.assertAlmostEqual(limits[0]["percent"], 70.0)

    def test_plan_label_reads_the_subscription_and_multiplier(self):
        self.assertEqual(MODULE.claude_plan({"subscriptionType": "pro"}), "Pro")
        self.assertEqual(MODULE.claude_plan({"subscriptionType": "max", "rateLimitTier": "max_20x"}), "Max 20x")

    def test_missing_login_is_an_error_not_an_empty_card(self):
        with patch.object(MODULE, "read_json", return_value={}):
            with self.assertRaises(MODULE.SyncError):
                MODULE.collect_claude_limits()


class CodexLimitsTests(unittest.TestCase):
    def test_weekly_and_session_windows_are_named_by_their_length(self):
        limits = MODULE.codex_limits({
            "primary": {"usedPercent": 81, "windowDurationMins": 10080, "resetsAt": 1793410.0},
            "secondary": {"usedPercent": 12, "windowDurationMins": 300, "resetsAt": 1792000.0},
        })
        self.assertEqual([item["label"] for item in limits], ["Weekly (7-day)", "5h window"])
        self.assertAlmostEqual(limits[0]["percent"], 81.0)
        self.assertEqual(MODULE.window_period("5h window").seconds, 5 * 3600)

    def test_spend_limit_uses_the_amounts_not_the_rounded_share(self):
        limits = MODULE.codex_limits({"individualLimit": {"limit": 200, "used": 50, "remainingPercent": 75}})
        self.assertEqual(limits[0]["label"], "Spend limit")
        self.assertAlmostEqual(limits[0]["percent"], 25.0)

    def test_window_without_used_percent_is_skipped(self):
        self.assertEqual(MODULE.codex_limits({"primary": {"windowDurationMins": 10080}}), [])

    def test_rpc_failure_keeps_the_record_limits_available(self):
        record = {"limits": [{"label": "Weekly (7-day)", "percent": 0.55, "resetsAt": "2026-10-31T02:56:59+00:00"}]}
        rows = MODULE.record_limits(record)
        self.assertAlmostEqual(rows[0]["percent"], 55.0)
        with tempfile.TemporaryDirectory() as directory:
            with patch.object(MODULE, "LIVE_LIMITS_STATE", Path(directory) / "live-limits.json"):
                with patch.object(MODULE, "collect_codex_limits", side_effect=MODULE.SyncError("Codex did not answer the limits check")):
                    limits, plan, error = MODULE.native_limits("codex")
        self.assertEqual(limits, [])
        self.assertEqual(plan, "")
        self.assertEqual(error, "Codex did not answer the limits check")


class LiveLimitsCacheTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.state = Path(self.directory.name) / "live-limits.json"
        self.patch = patch.object(MODULE, "LIVE_LIMITS_STATE", self.state)
        self.patch.start()
        self.addCleanup(self.patch.stop)

    def _answer(self, fetched_at=1000.0):
        MODULE.remember_live_limits("codex", {"fetchedAt": fetched_at, "plan": "Plus",
                                              "limits": [{"label": "Weekly (7-day)", "percent": 83.0}]})

    def test_recent_answer_is_reused(self):
        self._answer()
        limits, plan, error, cached = MODULE.cached_live_limits("codex", now=1100.0)
        self.assertTrue(cached)
        self.assertEqual(error, "")
        self.assertEqual(plan, "Plus")
        self.assertAlmostEqual(limits[0]["percent"], 83.0)

    def test_stale_answer_is_not(self):
        self._answer()
        self.assertEqual(MODULE.cached_live_limits("codex", now=1000.0 + MODULE.LIVE_LIMITS_TTL["codex"] + 1), ([], "", "", False))

    def test_a_failure_is_remembered_longer_than_an_answer(self):
        MODULE.remember_live_limits("claude", {"failedAt": 1000.0, "error": "provider rate-limited the usage check"})
        limits, plan, error, cached = MODULE.cached_live_limits("claude", now=1000.0 + MODULE.LIVE_LIMITS_BACKOFF - 1)
        self.assertTrue(cached)
        self.assertEqual(limits, [])
        self.assertIn("rate-limited", error)

    def test_the_collector_is_skipped_while_the_answer_is_fresh(self):
        self._answer(fetched_at=time.time())
        with patch.object(MODULE, "collect_codex_limits", side_effect=AssertionError("probe must not run")):
            limits, plan, error = MODULE.native_limits("codex")
        self.assertEqual(error, "")
        self.assertEqual(plan, "Plus")
        self.assertEqual(len(limits), 1)

    def test_a_probe_that_runs_is_what_gets_cached(self):
        with patch.object(MODULE, "collect_codex_limits", return_value=([{"label": "Weekly (7-day)", "percent": 40.0}], "Plus")):
            limits, plan, error = MODULE.native_limits("codex")
        self.assertEqual(error, "")
        self.assertEqual(len(limits), 1)
        cached_limits, cached_plan, _, cached = MODULE.cached_live_limits("codex")
        self.assertTrue(cached)
        self.assertEqual(cached_plan, "Plus")
        self.assertAlmostEqual(cached_limits[0]["percent"], 40.0)


class RateLimitBackoffTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.patch = patch.object(MODULE, "LIVE_LIMITS_STATE", Path(self.directory.name) / "live-limits.json")
        self.patch.start()
        self.addCleanup(self.patch.stop)

    def test_retry_after_is_carried_out_of_the_http_layer(self):
        error = MODULE.SyncError("provider rate-limited the usage check", 124)
        self.assertEqual(error.retry_after, 124.0)

    def test_a_named_wait_outlasts_the_default_backoff(self):
        MODULE.remember_live_limits("claude", {"failedAt": 1000.0, "error": "rate limited", "retryAfter": 3600})
        _, _, error, cached = MODULE.cached_live_limits("claude", now=1000.0 + MODULE.LIVE_LIMITS_BACKOFF + 60)
        self.assertTrue(cached)
        self.assertEqual(error, "rate limited")

    def test_the_default_backoff_survives_a_short_provider_wait(self):
        # 120s is Anthropic's usual Retry-After; the default backoff is longer,
        # so the probe does not come back early into another refusal.
        MODULE.remember_live_limits("claude", {"failedAt": 1000.0, "error": "rate limited", "retryAfter": 120})
        _, _, error, cached = MODULE.cached_live_limits("claude", now=1000.0 + 130)
        self.assertTrue(cached)
        self.assertEqual(error, "rate limited")

    def test_the_wait_expires(self):
        MODULE.remember_live_limits("claude", {"failedAt": 1000.0, "error": "rate limited", "retryAfter": 120})
        self.assertEqual(MODULE.cached_live_limits("claude", now=1000.0 + MODULE.LIVE_LIMITS_BACKOFF + 1), ([], "", "", False))

class HarnessLedgerTests(unittest.TestCase):
    """Claude Code and Codex log their own turns, which keeps usage moving
    without waiting for Omarchy's updater to run."""

    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.pricing = {"pricing": {
            "claude-sonnet-5-5": {"input": 2, "output": 10, "cacheRead": 0.1, "cacheWrite": 2.5},
            "gpt-6-astra": {"input": 10, "output": 50, "cacheRead": 1, "cacheWrite": 12.5},
        }}
        self.now = MODULE.dt.datetime.now().astimezone()

    def _stamp(self, moment=None):
        moment = moment or self.now
        return moment.astimezone(MODULE.dt.timezone.utc).isoformat().replace("+00:00", "Z")

    def _claude_line(self, role="assistant", model="claude-sonnet-5-5", usage=None, stamp=None):
        return json.dumps({"type": role, "sessionId": "session-one", "timestamp": stamp or self._stamp(),
                           "message": {"role": role, "model": model,
                                       "usage": usage if usage is not None else {
                                           "input_tokens": 100, "output_tokens": 50,
                                           "cache_read_input_tokens": 1000,
                                           "cache_creation_input_tokens": 400}}})

    def _claude(self, lines):
        path = self.root / "claude" / "projects" / "project-one" / "session-one.jsonl"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("\n".join(lines) + "\n")
        with patch.object(MODULE, "CLAUDE_PROJECTS", self.root / "claude" / "projects"):
            return MODULE.claude_ledger(self.pricing)["claude"]

    def test_claude_turn_is_counted_and_priced(self):
        bucket = self._claude([self._claude_line()])
        total = bucket["total"]
        self.assertEqual(total["tokens"], 1550)
        self.assertEqual((total["input"], total["output"], total["cacheRead"], total["cacheWrite"]), (100, 50, 1000, 400))
        self.assertEqual((total["requests"], total["sessions"]), (1, 1))
        self.assertTrue(total["priced"])
        self.assertAlmostEqual(total["cost"], (100 * 2 + 50 * 10 + 1000 * 0.1 + 400 * 2.5) / 1_000_000)
        self.assertIn(self.now.date().isoformat(), bucket["days"])
        self.assertIn(self.now.hour, bucket["hours"])

    def test_claude_placeholders_and_prompts_are_not_requests(self):
        bucket = self._claude([
            self._claude_line(model="<synthetic>", usage={"input_tokens": 0, "output_tokens": 0}),
            self._claude_line(role="user", usage={"input_tokens": 900, "output_tokens": 0}),
            self._claude_line(usage={"input_tokens": 0, "output_tokens": 0}),
        ])
        self.assertEqual(bucket["total"]["requests"], 0)
        self.assertEqual(bucket["total"]["tokens"], 0)

    def test_claude_unknown_model_stays_unpriced(self):
        bucket = self._claude([self._claude_line(model="claude-unlisted-9")])
        self.assertEqual(bucket["total"]["tokens"], 1550)
        self.assertFalse(bucket["total"]["priced"])

    def _codex(self, lines, name="rollout-one.jsonl"):
        path = self.root / "codex" / "2026" / "10" / "25" / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("\n".join(lines) + "\n")
        with patch.object(MODULE, "CODEX_SESSIONS", self.root / "codex"):
            return MODULE.codex_ledger(self.pricing)["codex"]

    def _codex_usage(self, input_tokens=1000, cached=800, output=100, write=0, stamp=None):
        return json.dumps({"type": "token_usage_record", "timestamp": stamp or self._stamp(),
                           "payload": {"usage": {"input_tokens": input_tokens, "cached_input_tokens": cached,
                                                 "cache_write_input_tokens": write, "output_tokens": output}}})

    def _codex_model(self, model="gpt-6-astra", stamp=None):
        return json.dumps({"type": "turn_context", "timestamp": stamp or self._stamp(),
                           "payload": {"model": model}})

    def test_codex_cached_input_is_not_billed_twice(self):
        bucket = self._codex([self._codex_model(), self._codex_usage()])
        total = bucket["total"]
        self.assertEqual((total["input"], total["cacheRead"], total["output"]), (200, 800, 100))
        self.assertEqual(total["tokens"], 1100)
        self.assertEqual(total["requests"], 1)
        self.assertAlmostEqual(total["cost"], (200 * 10 + 100 * 50 + 800 * 1) / 1_000_000)
        self.assertIn("gpt-6-astra", bucket["models"])

    def test_codex_model_comes_from_the_turn_context(self):
        bucket = self._codex([self._codex_model("gpt-6.1-sol"), self._codex_usage()])
        self.assertIn("gpt-6.1-sol", bucket["models"])
        self.assertFalse(bucket["total"]["priced"])

    def test_a_codex_session_without_a_turn_context_still_counts(self):
        bucket = self._codex([self._codex_usage()])
        self.assertEqual(bucket["total"]["tokens"], 1100)
        self.assertIn("codex-unknown", bucket["models"])

    def test_native_provider_prefers_the_ledger_over_the_record(self):
        records = self.root / "agents"
        records.mkdir()
        (records / "claude.json").write_text(json.dumps({
            "tierLabel": "Pro", "recentDays": [{"date": self.now.date().isoformat(), "messageCount": 0}],
            "todayTotalTokens": 0, "modelUsage": {}, "totalPrompts": 1, "totalSessions": 1}))
        bucket = self._claude([self._claude_line()])
        with patch.object(MODULE, "AGENT_RECORDS", records):
            with patch.object(MODULE, "native_limits", return_value=([], "", "rate limited")):
                provider = MODULE.native_provider("claude", self.pricing, bucket)
        self.assertEqual(provider["total"]["tokens"], 1550)
        self.assertEqual(provider["today"]["tokens"], 1550)
        self.assertEqual(provider["status"], "ready")

    def test_live_limits_carry_the_time_they_were_measured(self):
        records = self.root / "agents"
        records.mkdir()
        row = MODULE.limit_row("Weekly (7-day)", 15.0, 1793514407)
        with patch.object(MODULE, "AGENT_RECORDS", records):
            with patch.object(MODULE, "native_limits", return_value=([row], "Plus", "")):
                with patch.object(MODULE, "live_limits_state",
                                  return_value={"codex": {"fetchedAt": 1792900000.0}}):
                    provider = MODULE.native_provider("codex", self.pricing)
        self.assertEqual(provider["limitsCheckedAt"], 1792900000000)

    def test_a_provider_without_a_probe_has_no_measurement_time(self):
        records = self.root / "agents"
        records.mkdir()
        (records / "codex.json").write_text(json.dumps({"limits": [{"label": "Weekly (7-day)", "percent": 40}]}))
        with patch.object(MODULE, "AGENT_RECORDS", records):
            with patch.object(MODULE, "native_limits", return_value=([], "", "rate limited")):
                provider = MODULE.native_provider("codex", self.pricing)
        self.assertEqual(provider["limitsCheckedAt"], 0)
        self.assertEqual(provider["limitsSource"], "record")


class ProviderSettingsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        for name, path in (("CONFIG", "config.json"), ("CACHE", "private/data.json"), ("LIVE_LIMITS_STATE", "live.json"),
                           ("DATA_HOME", "data"), ("AGENT_RECORDS", "records"), ("PI_SESSIONS", "pi"),
                           ("CLAUDE_PROJECTS", "claude/projects"), ("CODEX_SESSIONS", "codex"),
                           ("CLAUDE_CONFIG", "claude"), ("RUNTIME_DIR", "runtime")):
            patcher = patch.object(MODULE, name, self.root / path)
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_catalog_never_exposes_configuration_or_credentials(self):
        MODULE.atomic_json(MODULE.CONFIG, {"providers": {"zai": {"secretKey": "PRIVATE_NAME", "token": "PRIVATE_VALUE"}}, "pricing": {"custom": {"input": 3}}})
        result = MODULE.provider_settings()
        self.assertEqual(len(result["providers"]), len(MODULE.PROVIDERS))
        self.assertNotIn("PRIVATE_VALUE", json.dumps(result))
        self.assertEqual(set(result["providers"][0]), {"id", "name", "enabled", "secretName", "region"})

    def test_disable_and_enable_preserve_other_configuration(self):
        original = {"providers": {"zai": {"region": "cn", "secretKey": "CUSTOM_NAME"}}, "pricing": {"custom": {"input": 3}}, "extra": 42}
        MODULE.atomic_json(MODULE.CONFIG, original)
        MODULE.configure_provider("zai", "disable")
        self.assertFalse(MODULE.load_config()["providers"]["zai"]["enabled"])
        MODULE.configure_provider("zai", "enable")
        saved = MODULE.read_json(MODULE.CONFIG, {})
        self.assertTrue(saved["providers"]["zai"].pop("enabled"))
        saved.pop("providerOrder")
        self.assertEqual(saved, original)

    def test_order_is_completed_deduplicated_and_validated(self):
        self.assertEqual(MODULE.provider_order({"providerOrder": ["codex", "bad", "codex", {}, None]}),
                         ["codex", "opencode-go", "zai", "claude", "deepseek"] + list(MODULE.PROVIDERS[len(MODULE.DEFAULT_PROVIDERS):]))
        self.assertEqual(MODULE.provider_order({"providerOrder": "codex"}), list(MODULE.PROVIDERS))

    def test_move_persists_order_and_updates_snapshot(self):
        MODULE.atomic_json(MODULE.CACHE, MODULE.empty_cache())
        MODULE.configure_provider("zai", "up")
        expected = ["zai", "opencode-go", "claude", "codex", "deepseek"] + list(MODULE.PROVIDERS[len(MODULE.DEFAULT_PROVIDERS):])
        self.assertEqual(MODULE.load_config()["providerOrder"], expected)
        self.assertEqual([p["id"] for p in MODULE.read_json(MODULE.CACHE, {})["providers"]], expected[:len(MODULE.DEFAULT_PROVIDERS)])
        MODULE.configure_provider("zai", "up")
        self.assertEqual(MODULE.load_config()["providerOrder"], expected)
        MODULE.configure_provider("zai", "down")
        self.assertEqual(MODULE.load_config()["providerOrder"], list(MODULE.PROVIDERS))

    def test_drag_reorders_atomically_and_preserves_settings(self):
        MODULE.atomic_json(MODULE.CONFIG, {"pricing": {"custom": {"input": 2}}})
        MODULE.configure_provider("codex", "move", before="opencode-go")
        self.assertEqual(MODULE.load_config()["providerOrder"][0], "codex")
        MODULE.configure_provider("codex", "move")
        self.assertEqual(MODULE.load_config()["providerOrder"][-1], "codex")
        self.assertEqual(MODULE.read_json(MODULE.CONFIG, {})["pricing"], {"custom": {"input": 2}})
        previous = MODULE.CONFIG.read_bytes()
        for target in ("bad", "codex"):
            with self.assertRaises(MODULE.SyncError):
                MODULE.configure_provider("codex", "move", before=target)
            self.assertEqual(MODULE.CONFIG.read_bytes(), previous)

    def test_disable_removes_cached_card_even_before_sync(self):
        MODULE.atomic_json(MODULE.CACHE, MODULE.empty_cache())
        MODULE.configure_provider("claude", "disable")
        self.assertNotIn("claude", [p["id"] for p in MODULE.read_json(MODULE.CACHE, {})["providers"]])

    def test_invalid_action_cannot_change_files(self):
        for provider, action in (("unknown", "enable"), ("zai", "delete")):
            with self.assertRaises(MODULE.SyncError):
                MODULE.configure_provider(provider, action)
        self.assertFalse(MODULE.CONFIG.exists())

    def test_invalid_config_is_preserved(self):
        MODULE.CONFIG.write_text("{broken")
        with self.assertRaises(MODULE.SyncError):
            MODULE.configure_provider("zai", "disable")
        self.assertEqual(MODULE.CONFIG.read_text(), "{broken")

    def test_disabled_providers_make_no_external_requests(self):
        MODULE.CONFIG.write_text(json.dumps({"providers": {p: {"enabled": False} for p in MODULE.PROVIDERS}}))
        with patch.object(MODULE.subprocess, "run") as run, \
             patch.object(MODULE.subprocess, "Popen") as popen, \
             patch.object(MODULE.urllib.request, "build_opener") as http:
            self.assertEqual(MODULE.sync()["providers"], [])
            run.assert_not_called()
            popen.assert_not_called()
            http.assert_not_called()

    def test_sync_uses_saved_order_and_omits_disabled_cards(self):
        MODULE.CONFIG.write_text(json.dumps({"providerOrder": ["gemini", "openai-api"],
            "providers": {p: {"enabled": p in ("gemini", "openai-api")} for p in MODULE.PROVIDERS}}))
        result = MODULE.sync()
        self.assertEqual([p["id"] for p in result["providers"]], ["gemini", "openai-api"])
        self.assertEqual(json.loads(MODULE.CACHE.read_text()), result)


class CatalogCollectorTests(unittest.TestCase):
    def collect(self, provider, payload, region="global"):
        with patch.object(MODULE, "request_json", return_value=payload) as request:
            result = MODULE.collect_catalog_provider(provider, "test-key", region)
        self.assertEqual(request.call_args.args[1], {"Authorization": "Bearer test-key"})
        return result

    def test_openrouter_key_budget_is_not_account_balance(self):
        limits, balance, plan = self.collect("openrouter", {"data": {"limit": "10", "limit_remaining": "7.5", "usage": 100}})
        self.assertEqual(limits[0]["percent"], 25)
        self.assertEqual(limits[0]["resetsAt"], "")
        self.assertEqual(balance, [])

    def test_openrouter_unlimited_key_has_no_fake_percentage(self):
        self.assertEqual(self.collect("openrouter", {"data": {"limit": None, "usage": 12}})[0], [])

    def test_moonshot_balance_and_region(self):
        payload = {"code": 0, "status": True, "data": {"available_balance": "12.345"}}
        self.assertEqual(self.collect("moonshot", payload)[1][0], {"currency": "USD", "total": "12.345"})
        with patch.object(MODULE, "request_json", return_value=payload) as request:
            result = MODULE.collect_catalog_provider("moonshot", "test-key", "cn")
        self.assertIn("api.moonshot.cn/", request.call_args.args[0])
        self.assertEqual(result[1][0]["currency"], "CNY")

    def test_kimi_ratios_and_utc_reset(self):
        limits, _, _ = self.collect("kimi-code", {"usages": {
            "limit_5h": {"used_ratio": "0.25", "reset_time": "2099-01-01T12:00:00+05:00"},
            "limit_7d": {"used_ratio": 0.8}}})
        self.assertEqual([r["percent"] for r in limits], [25, 80])
        self.assertEqual(limits[0]["resetsAt"], "2099-01-01T07:00:00+00:00")

    def test_kimi_legacy_counts(self):
        limits, _, _ = self.collect("kimi-code", {"usage": {"limit": "200", "used": "50"}, "limits": []})
        self.assertEqual(limits[0]["percent"], 25)

    def test_minimax_usage_count_means_remaining(self):
        limits, _, _ = self.collect("minimax", {"base_resp": {"status_code": 0}, "model_remains": [
            {"model_name": "speech", "current_interval_total_count": 100, "current_interval_usage_count": 0},
            {"model_name": "MiniMax-M3", "current_interval_total_count": 1000, "current_interval_usage_count": 750,
             "current_weekly_total_count": 5000, "current_weekly_usage_count": 1000, "end_time": 4070908800000}]})
        self.assertEqual([r["percent"] for r in limits], [25, 80])
        self.assertTrue(limits[0]["resetsAt"].startswith("2099-"))

    def test_missing_or_bad_measurements_are_errors(self):
        cases = [("openrouter", {"data": {"usage": 1, "limit": 10}}),
                 ("openrouter", {"data": {"usage": None}}),
                 ("moonshot", {"code": 1, "data": {"available_balance": 0}}),
                 ("moonshot", {"data": {"available_balance": "nan"}}),
                 ("kimi-code", {"usages": {"limit_5h": {"used_ratio": None}}}),
                 ("kimi-code", {"usages": {"limit_5h": {"used_ratio": True}}}),
                 ("minimax", {"base_resp": {"status_code": 1004}, "model_remains": []}),
                 ("minimax", {"base_resp": {"status_code": 0}, "model_remains": [{"model_name": "general", "current_interval_total_count": 0}]})]
        for provider, payload in cases:
            with self.subTest(provider=provider, payload=payload), self.assertRaises(MODULE.SyncError):
                self.collect(provider, payload)

    def test_http_failure_is_not_an_empty_card(self):
        with patch.object(MODULE, "request_json", side_effect=MODULE.SyncError("provider rate-limited the usage check", 90)):
            with self.assertRaises(MODULE.SyncError) as error:
                MODULE.collect_catalog_provider("openrouter", "test-key")
        self.assertEqual(error.exception.retry_after, 90)


class CatalogConnectionTests(unittest.TestCase):
    setUp = ProviderSettingsTests.setUp

    def test_new_providers_are_opt_in(self):
        config = MODULE.load_config()
        self.assertTrue(all(config["providers"][p]["enabled"] for p in MODULE.DEFAULT_PROVIDERS))
        self.assertTrue(all(not config["providers"][p]["enabled"] for p in MODULE.PROVIDERS if p not in MODULE.DEFAULT_PROVIDERS))

    def test_connect_saves_only_secret_reference_and_region(self):
        result = MODULE.configure_provider("moonshot", "connect", "MY_MOONSHOT", "cn")
        entry = MODULE.load_config()["providers"]["moonshot"]
        self.assertEqual(entry, {"enabled": True, "secretKey": "MY_MOONSHOT", "region": "cn"})
        self.assertTrue(next(p for p in result["providers"] if p["id"] == "moonshot")["enabled"])

    def test_invalid_connection_does_not_write_config(self):
        for provider, name, region in [("moonshot", "sk-secret-value!", "global"), ("moonshot", "KEY", "unknown"), ("codex", "KEY", "global")]:
            with self.assertRaises(MODULE.SyncError):
                MODULE.configure_provider(provider, "connect", name, region)
        self.assertFalse(MODULE.CONFIG.exists())

    def test_new_provider_missing_secret_isolated(self):
        config = MODULE.load_config()
        for p in config["providers"]:
            config["providers"][p]["enabled"] = p == "openrouter"
        with patch.object(MODULE, "auth_file_key", return_value=""), patch.object(MODULE, "cached_key", return_value=("", "")), \
             patch.object(MODULE, "RUNTIME_DIR", self.root / "runtime"), \
             patch.object(MODULE, "fetch_bws_keys", return_value=({}, {"openrouter": "secret OPENROUTER_API_KEY was not found in Bitwarden"})):
            keys, errors = MODULE.credentials(config)
        self.assertEqual(keys, {})
        self.assertEqual(set(errors), {"openrouter"})


class CatalogIntegrationTests(unittest.TestCase):
    setUp = ProviderSettingsTests.setUp

    def test_sync_caches_quota_backs_off_and_recovers_without_leaking_credentials(self):
        MODULE.CONFIG.write_text(json.dumps({"providers": {p: {"enabled": p == "openrouter"} for p in MODULE.PROVIDERS}}))
        auth = MODULE.DATA_HOME / "opencode/auth.json"
        auth.parent.mkdir(parents=True)
        auth.write_text(json.dumps({"openrouter": {"key": "PRIVATE_TEST_KEY"}}))
        # The session runner uses 077; that would hide missing permission fixes.
        previous_umask = os.umask(0o022)
        self.addCleanup(os.umask, previous_umask)
        now = 1_800_000_000
        with patch.object(MODULE.time, "time", return_value=now) as clock, \
             patch.object(MODULE.urllib.request, "build_opener") as opener:
            http = opener.return_value.open
            http.side_effect = lambda *a, **kw: io.BytesIO(b'{"data":{"usage":2.5,"limit":10,"limit_remaining":7.5}}')
            fresh = MODULE.sync()
            provider = fresh["providers"][0]
            self.assertEqual(provider["limits"][0]["percent"], 25)
            self.assertEqual(provider["limitsSource"], "live")
            self.assertFalse(provider["stale"])
            self.assertEqual(json.loads(MODULE.CACHE.read_text()), fresh)
            self.assertNotIn("PRIVATE_TEST_KEY", json.dumps(fresh))
            self.assertEqual(MODULE.CACHE.stat().st_mode & 0o777, 0o600)
            self.assertEqual(MODULE.CACHE.parent.stat().st_mode & 0o777, 0o700)
            request = http.call_args.args[0]
            self.assertEqual(request.full_url, "https://openrouter.ai/api/v1/key")
            self.assertEqual(request.get_header("Authorization"), "Bearer PRIVATE_TEST_KEY")
            clock.return_value = now + 60
            cached = MODULE.sync()["providers"][0]
            self.assertEqual(cached["limits"], provider["limits"])
            self.assertEqual(cached["limitsCheckedAt"], provider["limitsCheckedAt"])
            self.assertEqual(http.call_count, 1, "Fresh quota caused another HTTP request")

            # An old/foreign cache may contain credentials; only display data may
            # survive a failed refresh. The input must actually contain the secret.
            fresh["providers"][0]["token"] = "PRIVATE_OLD_TOKEN"
            fresh["providers"][0]["Authorization"] = "Bearer PRIVATE_OLD_TOKEN"
            MODULE.CACHE.write_text(json.dumps(fresh))
            clock.return_value = now + 301
            http.side_effect = HTTPError(request.full_url, 429, "rate limited", {"Retry-After": "1200"}, None)
            stale = MODULE.sync()["providers"][0]
            self.assertEqual(stale["limits"], provider["limits"])
            self.assertTrue(stale["stale"])
            self.assertTrue(stale["error"])
            self.assertEqual(http.call_count, 2)
            for secret in ("PRIVATE_TEST_KEY", "PRIVATE_OLD_TOKEN", "Authorization"):
                self.assertNotIn(secret, MODULE.CACHE.read_text())

            # Past the default backoff, but still inside the server's Retry-After.
            clock.return_value = now + 1000
            self.assertTrue(MODULE.sync()["providers"][0]["stale"])
            self.assertEqual(http.call_count, 2, "Retry-After was ignored")
            clock.return_value = now + 1502
            http.side_effect = lambda *a, **kw: io.BytesIO(b'{"data":{"usage":5,"limit":10,"limit_remaining":5}}')
            recovered = MODULE.sync()["providers"][0]
            self.assertEqual(http.call_count, 3)
            self.assertEqual(recovered["limits"][0]["percent"], 50)
            self.assertFalse(recovered["stale"])
            self.assertEqual(recovered["error"], "")

    def test_api_ledger_attribution_excludes_subscription_harnesses(self):
        helpers = PiLedgerTests()
        ledger = helpers._ledger({"test.jsonl": [
            helpers._turn("2026-10-24T10:00:00Z", provider=p, cost=1) for p in
            ("openrouter", "kimi-coding", "moonshot", "minimax-coding-plan", "openai", "google", "openai-codex", "google-gemini-cli")]})
        for p in ("openrouter", "kimi-code", "moonshot", "minimax", "openai-api", "gemini"):
            self.assertEqual(ledger[p]["total"]["requests"], 1)
            self.assertEqual(ledger[p]["total"]["cost"], 1)

    def test_opencode_attributes_new_api_providers(self):
        import sqlite3
        database = self.root / "opencode/opencode.db"
        database.parent.mkdir()
        with closing(sqlite3.connect(database)) as connection, connection:
            connection.execute("CREATE TABLE message (data TEXT, time_created INTEGER)")
            for provider in ("openrouter", "kimi-for-coding", "moonshotai", "minimax-coding-plan", "openai", "google", "openai-codex", "google-gemini-cli"):
                message = {"role": "assistant", "providerID": provider, "modelID": "unknown", "tokens": {"input": 100}, "cost": 0.1}
                connection.execute("INSERT INTO message VALUES (?, ?)", (json.dumps(message), int(time.time() * 1000)))
        with patch.object(MODULE, "DATA_HOME", self.root):
            ledger = MODULE.opencode_ledger({"pricing": {}})
        for p in ("openrouter", "kimi-code", "moonshot", "minimax", "openai-api", "gemini"):
            self.assertEqual(ledger[p]["total"]["requests"], 1)
            self.assertEqual(ledger[p]["total"]["cost"], 0.1)


class IslandAggregateTests(unittest.TestCase):
    def test_mixed_pricing_remains_visible_in_buckets(self):
        priced = MODULE.empty_metrics(); priced["tokens"] = 100
        MODULE.price_metrics(priced, 1.0)
        unknown = MODULE.empty_metrics(); unknown["tokens"] = 40
        MODULE.price_metrics(unknown, -1.0)
        MODULE.merge_metrics(priced, unknown)
        day = MODULE.days_series({MODULE.dt.date.today().isoformat(): priced})[-1]
        self.assertTrue(day["priced"])
        self.assertEqual(day["unpricedTokens"], 40)
        self.assertEqual(day["cost"], 1.0)


class SyncSpeedAndStabilityTests(unittest.TestCase):
    setUp = ProviderSettingsTests.setUp

    def test_incremental_ledger_cache_skips_unchanged_and_re_parses_modified(self):
        path = MODULE.CODEX_SESSIONS / "2026" / "12" / "11" / "rollout-cached.jsonl"
        path.parent.mkdir(parents=True, exist_ok=True)
        stamp = MODULE.dt.datetime.now().astimezone().astimezone(MODULE.dt.timezone.utc).isoformat().replace("+00:00", "Z")
        line1 = json.dumps({"type": "token_usage_record", "timestamp": stamp,
                            "payload": {"usage": {"input_tokens": 500, "cached_input_tokens": 0, "output_tokens": 100}}})
        path.write_text(line1 + "\n")
        pricing = {"pricing": {}}
        cache = MODULE.load_ledger_cache(pricing["pricing"])
        first = MODULE.codex_ledger(pricing, cache)["codex"]
        self.assertEqual(first["total"]["tokens"], 600)
        self.assertTrue(cache["_dirty"])
        MODULE.save_ledger_cache(cache)

        reloaded = MODULE.load_ledger_cache(pricing["pricing"])
        with patch.object(MODULE, "_parse_codex_file", side_effect=AssertionError("unchanged file must use cache")):
            second = MODULE.codex_ledger(pricing, reloaded)["codex"]
        self.assertEqual(second["total"]["tokens"], 600)
        self.assertEqual(second["total"]["sessions"], 1)
        self.assertFalse(reloaded["_dirty"])

        # Appending a turn changes file size/mtime and must re-parse.
        path.write_text(line1 + "\n" + line1 + "\n")
        third = MODULE.codex_ledger(pricing, reloaded)["codex"]
        self.assertEqual(third["total"]["tokens"], 1200)
        self.assertTrue(reloaded["_dirty"])

    def test_native_provider_preserves_previous_limits_when_probe_fails(self):
        prev_limits = [MODULE.limit_row("Weekly (7-day)", 42.0, "2099-01-01T00:00:00+00:00")]
        previous = {"id": "codex", "limits": prev_limits, "plan": "Plus",
                    "limitsSource": "live", "limitsCheckedAt": 1792900000000, "syncedAt": 1792900000000}
        provider = MODULE.native_provider("codex", {"pricing": {}}, None, previous,
                                          live_result=([], "", "Codex did not answer the limits check"))
        self.assertEqual(provider["limits"], prev_limits)
        self.assertEqual(provider["plan"], "Plus")
        self.assertEqual(provider["limitsCheckedAt"], 1792900000000)
        self.assertTrue(provider["stale"])
        self.assertIn("Codex did not answer", provider["error"])
        self.assertEqual(provider["status"], "ready")

    def test_request_json_retries_transient_503_once(self):
        attempts = {"count": 0}
        def fake_open(*args, **kwargs):
            attempts["count"] += 1
            if attempts["count"] == 1:
                raise HTTPError("https://api.deepseek.com/user/balance", 503, "busy", {}, io.BytesIO(b""))
            return io.BytesIO(b'{"is_available": true, "balance_infos": []}')
        with patch.object(MODULE.urllib.request, "build_opener") as opener, \
             patch.object(MODULE.time, "sleep") as sleep:
            opener.return_value.open.side_effect = fake_open
            result = MODULE.request_json("https://api.deepseek.com/user/balance", {})
        self.assertTrue(result["is_available"])
        self.assertEqual(attempts["count"], 2)
        sleep.assert_called_once()

    def test_request_json_does_not_retry_429(self):
        with patch.object(MODULE.urllib.request, "build_opener") as opener, \
             patch.object(MODULE.time, "sleep") as sleep:
            opener.return_value.open.side_effect = HTTPError("https://api.deepseek.com/user/balance", 429, "limit", {"Retry-After": "60"}, io.BytesIO(b""))
            with self.assertRaises(MODULE.SyncError) as err:
                MODULE.request_json("https://api.deepseek.com/user/balance", {})
        self.assertEqual(err.exception.retry_after, 60)
        self.assertEqual(opener.return_value.open.call_count, 1)
        sleep.assert_not_called()

    def test_sync_skips_disabled_ledgers(self):
        MODULE.CONFIG.write_text(json.dumps({"providers": {p: {"enabled": p == "gemini"} for p in MODULE.PROVIDERS}}))
        with patch.object(MODULE, "claude_ledger", side_effect=AssertionError("claude disabled")), \
             patch.object(MODULE, "codex_ledger", side_effect=AssertionError("codex disabled")):
            result = MODULE.sync()
        self.assertEqual([p["id"] for p in result["providers"]], ["gemini"])


class AntigravityCollectorTests(unittest.TestCase):
    setUp = ProviderSettingsTests.setUp

    def test_antigravity_limits_parses_groups_and_buckets(self):
        payload = {
            "command": {
                "data": {
                    "tier": "Pro",
                    "groups": [
                        {
                            "name": "Gemini",
                            "buckets": [
                                {"id": "Weekly", "remaining_fraction": 0.75, "reset_time": "2099-01-08T00:00:00Z"},
                                {"id": "Flash", "remaining_fraction": 0.2, "reset_time": "2099-01-02T00:00:00Z"},
                            ],
                        },
                        {
                            "id": "Claude",
                            "remaining_fraction": 0.0,
                            "reset_time": "2099-01-03T00:00:00Z",
                        },
                    ],
                }
            }
        }
        limits, plan = MODULE.antigravity_limits(payload)
        self.assertEqual(plan, "Pro")
        self.assertEqual([r["label"] for r in limits], ["Gemini · Weekly", "Gemini · Flash", "Claude"])
        self.assertAlmostEqual(limits[0]["percent"], 25.0)
        self.assertAlmostEqual(limits[0]["remaining"], 75.0)
        self.assertAlmostEqual(limits[1]["percent"], 80.0)
        self.assertTrue(limits[2]["exhausted"])
        self.assertEqual(limits[0]["resetsAt"], "2099-01-08T00:00:00+00:00")

    def test_antigravity_real_payload_normalizes_labels_and_ignores_epoch_zero_reset(self):
        payload = {
            "status": "SUCCESS",
            "command": {
                "name": "usage",
                "data": {
                    "groups": [
                        {
                            "name": "Gemini Models",
                            "buckets": [
                                {"id": "gemini-weekly", "name": "Weekly Limit Remaining", "window": "weekly",
                                 "remaining_fraction": 0.1685, "reset_time": "2099-12-13T12:11:48Z"},
                                {"id": "gemini-5h", "name": "Five Hour Limit Remaining", "window": "5h",
                                 "remaining_fraction": 0.9286, "reset_time": "2099-12-11T18:27:15Z"},
                            ],
                        },
                        {
                            "name": "Claude and GPT models",
                            "buckets": [
                                {"id": "3p-weekly", "name": "Weekly Limit Remaining", "window": "weekly",
                                 "remaining_fraction": 1, "reset_time": "1970-01-01T00:00:00Z"},
                                {"id": "3p-5h", "name": "Five Hour Limit Remaining", "window": "5h",
                                 "remaining_fraction": 1, "reset_time": "1970-01-01T00:00:00Z"},
                            ],
                        },
                    ],
                },
            },
        }
        limits, _ = MODULE.antigravity_limits(payload)
        self.assertEqual(
            [r["label"] for r in limits],
            ["Gemini · Weekly (7-day)", "Gemini · Session (5-hour)",
             "Claude & GPT · Weekly (7-day)", "Claude & GPT · Session (5-hour)"],
        )
        self.assertAlmostEqual(limits[0]["remaining"], 16.85, places=2)
        self.assertEqual(limits[0]["resetsAt"], "2099-12-13T12:11:48+00:00")
        self.assertAlmostEqual(limits[2]["remaining"], 100.0)
        self.assertEqual(limits[2]["resetsAt"], "")

    def test_antigravity_sign_in_error_is_safe_and_explicit(self):
        class Result:
            returncode = 0
            stdout = "Error: Please sign in to view account usage. Launch the CLI without arguments to sign in.\n"
            stderr = ""
        with patch.object(MODULE, "agy_binary", return_value="/usr/bin/agy"), \
             patch.object(MODULE.subprocess, "run", return_value=Result()):
            with self.assertRaises(MODULE.SyncError) as err:
                MODULE.collect_antigravity_limits()
        self.assertIn("not signed in", str(err.exception))

    def test_antigravity_sync_caches_15m_and_preserves_on_failure(self):
        MODULE.CONFIG.write_text(json.dumps({"providers": {p: {"enabled": p == "antigravity"} for p in MODULE.PROVIDERS}}))
        payload = json.dumps({"command": {"data": {"plan": "Ultra", "groups": [
            {"id": "Gemini", "buckets": [{"id": "Weekly", "remaining_fraction": 0.6, "reset_time": "2099-01-08T00:00:00Z"}]}
        ]}}})
        class OkResult:
            returncode = 0
            stdout = payload
            stderr = ""
        class FailResult:
            returncode = 1
            stdout = ""
            stderr = "HTTP 429 rate limit exceeded"
        now = 1_800_000_000.0
        with patch.object(MODULE, "agy_binary", return_value="/usr/bin/agy"), \
             patch.object(MODULE.time, "time", return_value=now) as clock, \
             patch.object(MODULE.subprocess, "run", return_value=OkResult()) as run:
            fresh = MODULE.sync()
            provider = fresh["providers"][0]
            self.assertEqual(provider["id"], "antigravity")
            self.assertEqual(provider["plan"], "Ultra")
            self.assertAlmostEqual(provider["limits"][0]["percent"], 40.0)
            self.assertEqual(provider["limitsSource"], "live")
            self.assertFalse(provider["stale"])
            self.assertEqual(run.call_count, 1)

            # Within 15-minute TTL: must reuse cache without invoking agy again.
            clock.return_value = now + 600
            cached = MODULE.sync()["providers"][0]
            self.assertEqual(cached["limits"], provider["limits"])
            self.assertEqual(run.call_count, 1)

            # After TTL expires and agy fails with 429: preserve previous limits as stale & back off.
            clock.return_value = now + 905
            run.return_value = FailResult()
            stale = MODULE.sync()["providers"][0]
            self.assertEqual(run.call_count, 2)
            self.assertEqual(stale["limits"], provider["limits"])
            self.assertTrue(stale["stale"])
            self.assertIn("rate-limited", stale["error"])

            # During 15-minute backoff: must not invoke agy again.
            clock.return_value = now + 1500
            still_stale = MODULE.sync()["providers"][0]
            self.assertEqual(run.call_count, 2)
            self.assertEqual(still_stale["limits"], provider["limits"])

            # Even if data.json is cleared or missing on restart, persistent live-limits
            # retains lastLimits so Antigravity quotas never vanish during backoff.
            MODULE.CACHE.unlink()
            recovered = MODULE.sync()["providers"][0]
            self.assertEqual(run.call_count, 2)
            self.assertEqual(recovered["limits"], provider["limits"])
            self.assertEqual(recovered["plan"], "Ultra")
            self.assertTrue(recovered["stale"])


if __name__ == "__main__":
    unittest.main()
