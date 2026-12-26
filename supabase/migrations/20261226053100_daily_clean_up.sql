-- Runs at 3 am in Dhaka.
select cron.schedule('daily-clean-up', '0 21 * * *', 'select private.clean_up()');
