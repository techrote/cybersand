"""Reconcile observed callback/tick batches without inventing per-tick latency."""


def validate_callback_coverage(raw, advances, sampling, ticks, cohorts, elapsed):
    callbacks = raw['callback_usec']
    if (not isinstance(advances, list) or not callbacks
            or len(advances) != len(callbacks)
            or any(type(n) is not int or n < 0 for n in advances)
            or any(type(n) is not int or n < 0 for n in callbacks)):
        raise ValueError('Missing or invalid per-callback semantic advances')
    if (sum(advances) != ticks
            or len(callbacks) != sum(c['callbacks'] for c in cohorts.values())
            or sum(callbacks) != sum(c['wall_usec'] for c in cohorts.values())
            or sum(callbacks) > elapsed):
        raise ValueError('Callback coverage disagrees with measured clocks')
    singles, batches, gap = [], 0, 0
    for duration, advance in zip(callbacks, advances):
        gap += duration
        if advance == 0:
            continue
        if advance == 1:
            singles.append(gap)
        else:
            batches += 1
        gap = 0
    if (singles != raw['observed_semantic_interval_usec']
            or batches != sampling['batched_tick_observations']):
        raise ValueError('Semantic observation gaps disagree with raw callback advances')
    # An empty single-tick distribution is legitimate only if this independent
    # replay proves all observed progress was batched. Other costs stay required.
    if not singles and not batches:
        raise ValueError('No observed semantic progress')
