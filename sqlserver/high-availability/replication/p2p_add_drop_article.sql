/*
 * p2p_add_drop_article.sql
 *
 * Purpose : Add or drop a table article in an existing peer-to-peer replication
 *           topology, with pre-checks and verification on every node.
 * Tested  : Written for SQL Server 2016 and later, Enterprise (peer-to-peer)
 * Changes : Sections 1 and 4 are read-only. Sections 2 and 3 change the
 *           publication and are commented out on purpose.
 * Usage   : Run section by section in SSMS, on EVERY node, in the publication
 *           database. Replace <PUBLICATION_DB>, <PUBLICATION>, <SCHEMA>,
 *           <TABLE> and <PEER_SERVER> first.
 *
 * WARNING : Rehearse on a test topology. Wait until pending commands are
 *           delivered and stop writes to the affected table before you change
 *           the publication, otherwise the peers can diverge.
 *
 * Author  : Mohamed Abouhashem
 */

USE [<PUBLICATION_DB>];
GO

/* ------------------------------------------------------------------ */
/* 1. Pre-checks (every node)                                          */
/* ------------------------------------------------------------------ */

-- The table must exist with the same definition and the same rows on all
-- peers, and it must have a primary key.
SELECT s.name                                          AS schema_name,
       t.name                                          AS table_name,
       OBJECTPROPERTY(t.object_id, 'TableHasPrimaryKey') AS has_primary_key,
       (SELECT SUM(p.rows)
          FROM sys.partitions AS p
         WHERE p.object_id = t.object_id
           AND p.index_id IN (0, 1))                   AS row_count
  FROM sys.tables  AS t
  JOIN sys.schemas AS s ON s.schema_id = t.schema_id
 WHERE s.name = N'<SCHEMA>'
   AND t.name = N'<TABLE>';

-- Articles currently in the publication
SELECT p.name AS publication, a.name AS article, a.dest_table
  FROM dbo.syspublications AS p
  JOIN dbo.sysarticles     AS a ON a.pubid = p.pubid
 WHERE p.name = N'<PUBLICATION>'
 ORDER BY a.name;
GO

/* ------------------------------------------------------------------ */
/* 2. Add an article                                                   */
/*    a) stop writes to the table and let replication catch up         */
/*    b) stop the Distribution Agents of the topology                  */
/*    c) run the block below on every node                             */
/*    d) start the agents, verify (section 4), then resume writes      */
/* ------------------------------------------------------------------ */

/*
EXEC sp_addarticle
     @publication               = N'<PUBLICATION>',
     @article                   = N'<TABLE>',
     @source_owner              = N'<SCHEMA>',
     @source_object             = N'<TABLE>',
     @destination_owner         = N'<SCHEMA>',
     @destination_table         = N'<TABLE>',
     @force_invalidate_snapshot = 0;
GO
*/

/* ------------------------------------------------------------------ */
/* 3. Drop an article                                                  */
/*    Same sequence: quiesce, stop agents, run on every node, start.   */
/*    <PEER_SERVER> is the OTHER node (SERVER or SERVER\INSTANCE).     */
/*    With more than two nodes, run sp_dropsubscription once per peer. */
/* ------------------------------------------------------------------ */

/*
EXEC sp_dropsubscription
     @publication = N'<PUBLICATION>',
     @article     = N'<TABLE>',
     @subscriber  = N'<PEER_SERVER>';
GO

-- Invalidates the current snapshot: needed to remove an article
EXEC sp_droparticle
     @publication               = N'<PUBLICATION>',
     @article                   = N'<TABLE>',
     @force_invalidate_snapshot = 1;
GO
*/

/* ------------------------------------------------------------------ */
/* 4. Verify (every node)                                              */
/* ------------------------------------------------------------------ */

-- After an add, expect one subscription row per peer for the new article.
-- After a drop, expect no rows.
SELECT p.name AS publication,
       a.name AS article,
       s.srvname AS subscriber,
       s.dest_db,
       s.status                      -- 2 = active
  FROM dbo.syspublications  AS p
  JOIN dbo.sysarticles      AS a ON a.pubid = p.pubid
  LEFT JOIN dbo.syssubscriptions AS s ON s.artid = a.artid
 WHERE p.name = N'<PUBLICATION>'
   AND a.name = N'<TABLE>'
 ORDER BY s.srvname;
GO
