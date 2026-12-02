-- Rows ingested while the bot container ran UTC were stored with an offset of 0,
-- so the model read every timestamp as UTC. 0014 fixed the rows that existed
-- then; this backfills the rows that accumulated before the images pinned the
-- process timezone to Asia/Shanghai.
UPDATE `events` SET `utc_offset_min` = 480 WHERE `utc_offset_min` = 0;
