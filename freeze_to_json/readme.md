### this is a relatively simple method to store contents of object collections in JSON format (freeze) and render the JSON content visible as relational "table" with a generated SELECT statement.
### The beauty of the method is that it is generic for any collection type and not limited to collections. Since the method uses a REF CURSOR, so it freezes the result set of the cursor
### the extraction query is generated to use the headings, data type etc revealed by DMSQ_SQL for the ref cursor. We may call this process thawing.
### Sofar only scalar data types (number, character string, date, timestamp ) can be "frozen" and "thawed".
