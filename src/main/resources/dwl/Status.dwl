fun blankStatus(resourceType, defaultDate, blockSize) = do {
var baseStatus = {
  "resourceType": resourceType,
  "date_from": defaultDate,
  "date_To": null,
  "status": "None"
}
---
baseStatus ++ if(resourceType != 'Process') (
	"rows": {
	    "total": 0,
	    "processed": 0,
	    "blockSize": blockSize
  	}) else {}
}

fun getStatus(statusses, resourceType) = do {
var resourceStatus = (statusses default []) filter ((c) -> c.resourceType == resourceType)
---
if(isEmpty(resourceStatus))
	blankStatus(resourceType, Mule::p('process.defaultFromDate'), if(resourceType != 'Process') Mule::p('emr.resource.' ++ resourceType ++ '.blockSize') else null)
else
	resourceStatus[0]
}

fun updateStatus(statusses, resourceType, status) = do {
var resource = getStatus(statusses, resourceType)
var resourceStatus = if(resource.status == 'Running')((resource - "status") ++ {"status": status }) else (resource)
---
	(statusses filter ((c) -> c.resourceType == resourceType)) << resourceStatus
}
fun updateStatusRows(statusses, resourceType, status, total, processed) = do {
var resource = getStatus(statusses, resourceType)
var resourceStatus = if(resource.status == 'Running')((resource - "status" -"rows") ++ {"status": status, "rows": { "total": total, "processed": processed } }) else (resource)
---
	(statusses filter ((c) -> c.resourceType == resourceType)) << resourceStatus
}

fun stopProcess(statusses) = statusses map (item) -> ({
    "resourceType": item.resourceType,
    "date_from": "process.timestamp.from",
    "date_To": "process.timestamp.to",
    "status": if(item.status == "Running") "Stopped" else item.status,
} ++ if(item.resourceType != "Process")(
	    "rows": item.rows
    ) else "")
    
