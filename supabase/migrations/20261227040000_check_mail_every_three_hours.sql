-- Mail is also read whenever Sumbeam is opened, so checking every three hours in between is enough.
select cron.schedule('gmail-sync', '0 */3 * * *', command) from cron.job where jobname = 'gmail-sync';
