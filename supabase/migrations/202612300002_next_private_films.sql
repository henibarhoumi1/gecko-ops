-- The new Gecko app: the videos of a delivery leave the open shelf.
--
-- Its addresses couldn't be guessed, but one that was copied out of the page opened the file for anybody, for ever. Now the shelf is
-- private: only the app's worker reads it, and it plays a video for the browser that opened the delivery, and for no other (web/worker/watch.ts).
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    update storage.buckets set public = false where id = 'deliveries';
  end if;
end
$do$;
