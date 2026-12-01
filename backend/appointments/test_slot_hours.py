"""
The OPD booking day runs 09:00-17:00 in 15-minute slots unless settings say
otherwise. Only the throwaway E2E backend widens it (config/settings/e2e.py),
so its same-day journey can book at any hour. Synthetic data only.
"""
from datetime import time

from django.test import SimpleTestCase, override_settings

from appointments.views import _day_slots


class SlotHoursTests(SimpleTestCase):
    def test_the_default_day_is_nine_to_five_in_quarter_hours(self):
        slots = _day_slots()

        self.assertEqual((slots[0], slots[-1], len(slots)), (time(9, 0), time(16, 45), 32))

    @override_settings(APPOINTMENT_DAY_START=time(0, 0), APPOINTMENT_DAY_END=time(23, 59))
    def test_settings_can_open_the_whole_day(self):
        slots = _day_slots()

        self.assertEqual((slots[0], slots[-1], len(slots)), (time(0, 0), time(23, 45), 96))

    @override_settings(APPOINTMENT_DAY_START=time(10, 0), APPOINTMENT_DAY_END=time(12, 0))
    def test_settings_can_narrow_the_day(self):
        self.assertEqual(_day_slots(), [time(10, 0), time(10, 15), time(10, 30), time(10, 45),
                                        time(11, 0), time(11, 15), time(11, 30), time(11, 45)])
