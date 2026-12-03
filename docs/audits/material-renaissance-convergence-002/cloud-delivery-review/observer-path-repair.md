# Auxiliary observer path correction

The initial observer run [47020520931](https://github.com/techrote/cybersand/actions/runs/47020520931) retained two setup failures before any application artifact was downloaded: the findings path was interpreted relative to the frozen validator checkout, and the metadata-only sparse checkout omitted the accepted CI execution policy JSON. The eight custody tests and both accepted provider-policy checks passed separately.

This successor resolves the findings path before changing the subprocess working directory and includes the original frozen policy directory. It does not alter the production candidate, original application artifacts, source identity checks, scene conditions or admission thresholds. The original failed observation remains available. Causal replay runs independently; its completed result is never inferred from these metadata/application setup failures.
