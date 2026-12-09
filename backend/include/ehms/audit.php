<?php
/* Append-only audit trail. Code must only ever INSERT into audit_log. */
function ehms_audit($actor, $action, $entityType = null, $entityUuid = null, $detail = null, $ip = null)
{
	hq("insert into audit_log (occurred_at,actor_client_id,actor_role,action,entity_type,entity_uuid,detail,ip) values (?,?,?,?,?,?,?,?)",
		array(ehms_utc_now(), $actor ? (int)$actor['id'] : null, $actor ? $actor['role'] : null, $action, $entityType, $entityUuid,
			$detail === null ? null : json_encode($detail), $ip));
}
