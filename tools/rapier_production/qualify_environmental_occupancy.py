"""Opt-in source-bound native occupancy witness; not full registry qualification."""
import sys
import qualify_application as application

CASE = ('environmental-vehicle-native-occupancy', 'test_environmental_vehicle_native_occupancy.gd',
        'ENVIRONMENTAL_VEHICLE_NATIVE_OCCUPANCY', False)

def main():
    if any(arg == '--cases' or arg.startswith('--cases=') for arg in sys.argv[1:]):
        raise SystemExit('Use original production runner for other cases.')
    application.CASES = [*application.CASES, CASE]
    sys.argv.extend(['--cases', CASE[0]])
    return application.main()

if __name__ == '__main__':
    raise SystemExit(main())
