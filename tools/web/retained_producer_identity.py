"""Exact supported producer identity for independent retained-package cases."""
import re

PRODUCERS = {
    '.github/workflows/web-post976-renaissance.yml': 'cybersand-web-post976-',
    '.github/workflows/web-cumulative-qualification-004.yml': 'cybersand-web-cumulative-004-',
}


def artifact_name(producer: dict, source_commit: str, profile: str) -> str:
    if (not re.fullmatch('[0-9a-f]{40}', source_commit) or profile not in ('compat', 'threaded')
            or producer.get('head_sha') != source_commit
            or producer.get('repository', {}).get('full_name') != 'techrote/cybersand'):
        raise ValueError('Producer run does not match the declared application source/profile')
    prefix = PRODUCERS.get(producer.get('path', '').split('@', 1)[0])
    if prefix is None:
        raise ValueError('Producer workflow is not a supported source-built application producer')
    return prefix + profile + '-' + source_commit


def chooser_variants(cases: list[str], early: str, compare: bool) -> list[tuple[str, str]]:
    if early not in ('0', '1'):
        raise ValueError('Unknown chooser subscription arm')
    if compare:
        if cases != ['cellular-materials'] or early != '0':
            raise ValueError('Paired chooser diagnosis requires the one original Materials case and no separate early selection')
        return [('control', '0'), ('early', '1')]
    return [('', early)]
