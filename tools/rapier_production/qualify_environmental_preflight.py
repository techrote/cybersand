"""Opt-in source-bound environmental preflight runner; never publishes a runtime."""
import sys
import qualify_application as application

CASE = ('environmental-vehicle-mixed-segmented', 'test_environmental_vehicle_mixed_segmented.gd',
        'ENVIRONMENTAL_VEHICLE_PREFLIGHT', False)

def main():
    if any(arg == '--cases' or arg.startswith('--cases=') for arg in sys.argv[1:]):
        raise SystemExit('This preflight runner selects only its new case; use the original runner for predecessor gates.')
    application.CASES = [*application.CASES, CASE]
    sys.argv.extend(['--cases', CASE[0]])
    return application.main()

if __name__ == '__main__':
    raise SystemExit(main())
