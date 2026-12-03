#include <check.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

START_TEST(test_clock_advances)
{
	struct timespec a, b;
	ck_assert_int_eq(clock_gettime(CLOCK_MONOTONIC, &a), 0);
	usleep(100000);
	ck_assert_int_eq(clock_gettime(CLOCK_MONOTONIC, &b), 0);
	ck_assert(b.tv_sec > a.tv_sec || b.tv_nsec > a.tv_nsec);
}
END_TEST

int main(void)
{
	Suite *s = suite_create("consumer");
	TCase *tc = tcase_create("core");
	tcase_add_test(tc, test_clock_advances);
	suite_add_tcase(s, tc);
	SRunner *sr = srunner_create(s);
	srunner_run_all(sr, CK_VERBOSE);
	int failed = srunner_ntests_failed(sr);
	srunner_free(sr);
	return failed ? EXIT_FAILURE : EXIT_SUCCESS;
}
