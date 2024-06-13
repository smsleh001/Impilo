%dw 2.0

import seconds from dw::core::Periods

var stsRunning = "Running"
var stsComplete = "Complete"
var stsStopped = "Stopped"
var stsError = "Error"
fun format(datetimeString) = datetimeString as String {format: "yyyy-MM-dd'T'HH:mm:ss"}

fun getResource(processStatus, resourceType) = do {
    (processStatus.resources filter ((rt) -> rt.resourceType == resourceType))[0] default {}
}

fun newProcess(history, dateFrom, dateTo, include, exclude) = do {
    var lastDate = if(isEmpty(dateFrom)) (if(!isEmpty(history)) history[0].dates.to else Mule::p('process.defaults.fromDate')) else dateFrom
    var startDate = ((now() >> "Africa/Johannesburg") as String {format: "yyyy-MM-dd'T'HH:mm:ss"})      
    var endDate = ((now() >> "Africa/Johannesburg") as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
    ---
    {         
        "status": stsRunning,
        "dates": {
            "from": format(lastDate),
            "to": format(dateTo),
        },
        "duration": {
            "start": startDate,
            "end": null,
            "seconds": (endDate - startDate) as Number,
        },
        "resources": []
    } ++ (if(!isEmpty(exclude)) {
        "exclude": exclude default [],
    } else if(!isEmpty(include)) {
        "include": include default []
    } else {})}

fun newResource(resourceType, dateFrom, dateTo, bundle, blockSize) = do {
var fromDate = ((if(!isEmpty(dateFrom)) dateFrom else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})      
var toDate = ((if(!isEmpty(dateTo)) dateTo else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
var startDate = ((now() >> "Africa/Johannesburg") as String {format: "yyyy-MM-dd'T'HH:mm:ss"})      
var endDate = ((now() >> "Africa/Johannesburg") as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
var duration = (startDate as DateTime as Number) - (endDate as DateTime as Number)
    ---
    {
        "resourceType": resourceType,    
        "status": stsRunning, 
        "dates": {
            "from": fromDate,
            "to": toDate,
        },
        "duration": {
            "start": startDate,
            "end": null,
            "seconds": duration,
        },
        "rows": {
            "total": bundle.total default 0,
            "processed": 0,
            "skipped": 0,
            "blockSize": blockSize
        }, 
        "contained": []
    }
}

fun containedResource(resourceType, processed, skipped, duration,blockSize) =                     {
    "resourceType": resourceType,    
    "rows": {
        "processed": processed,
        "skipped": skipped,
        "duration": duration,
        "blockSize": blockSize
    }
}

fun addContained(processStatus, parentType, resourceType, processed, skipped, duration,blockSize) = do {         
    var resource = getResource(processStatus, parentType)
    var filterContained = ((resource.contained filter ((rt) -> rt.resourceType == resourceType)) 
        default [])
    var contained = if(isEmpty(filterContained)) containedResource(resourceType, 0, 0, 0, blockSize) else filterContained[0]
    var newContained = combineContained(contained,containedResource(resourceType, processed, skipped, duration, blockSize))
    var newResource = (if(resource.contained?)(resource - "contained") else (resource)) ++ { "contained": (resource.contained filter (((rt) -> rt.resourceType != resourceType)) default []) << newContained}
    ---
    (processStatus - "resources") ++ ({"resources": (processStatus.resources filter ((r) -> r.resourceType != parentType) default []) << newResource})
} 

fun combineResource (existingResource, newResource) = do {
var dateStart = existingResource.duration.start
var dateEnd = ""
var startDate = ((if(!isEmpty(existingResource.duration.start)) newResource.duration.start else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})      
var endDate = ((if(!isEmpty(newResource.duration.end)) newResource.duration.end else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
var duration = ((startDate as DateTime as Number) - (endDate as DateTime as Number)) as Number
    ---
    {
        "resourceType": newResource.resourceType,    
        "status": newResource.status, 
        "dates": {
            "from": existingResource.dates.from,
            "to": existingResource.dates.to,
        },
        "duration": {
            "start": existingResource.duration.start,
            "end": newResource.duration.end,
            "seconds": duration
            ,
        },
        "rows": {
            "total": 0,
            "processed": 0,
            "skipped": 0,
            "blockSize": 75
        },
        "contained": (newResource.contained map (res) -> do {
            var existing = existingResource.contained filter ((rt) -> rt.resourceType == res.resourceType)
            ---
            if(!isEmpty(existing))
                combineContained(existing, res)
            else
                res
        }) default []
    }
}

fun combineContained (existingResource, newResource) = {
    "resourceType": existingResource.resourceType,    
    "rows": {
        "processed": existingResource.rows.processed + newResource.rows.processed,
        "skipped": existingResource.rows.skipped + newResource.rows.skipped,
        "duration": existingResource.rows.duration + newResource.rows.duration,
        "blockSize": existingResource.rows.blockSize 
    }    
}


fun doResourceUpdate(resource, status) = 
    if(resource.status == "Running")
        {"status": status } ++ (resource - "status")
    else
        resource

fun updateResourceRows(processStatus, resourceType, total, processed, skipped) = do {
var resource = getResource(processStatus, resourceType)
var newResource = (resource - "rows" - "contained") ++ {
        "rows": {
        "total": (total default 0) as Number, //(resource.rows.total default 0) + total as Number,
        "processed": (resource.rows.processed default 0) + (processed default 0),
        "skipped": (resource.rows.skipped default 0) + (skipped default 0),
        "blockSize": resource.rows.blockSize
    },
    "contained": resource.contained
}
---
    (processStatus - "resources") ++ {"resources": ((processStatus.resources filter (r) -> r.resourceType != resourceType) << newResource)}
}

fun setProcessStatus(processStatus, status) = do {
    var process = (processStatus - "resources")
    ---
    process ++ {"resources": processStatus.resources map (r) -> doResourceUpdate(r, status)}
}

fun setProcessEnd(processStatus) = do {
var startDate = ((if(!isEmpty(processStatus.duration.start)) processStatus.duration.start else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
var endDate = ((if(!isEmpty(processStatus.duration.end)) processStatus.duration.end else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
var duration = (endDate as DateTime as Number) - (startDate as DateTime as Number)
---
    {
        "status": processStatus.status,
        "include": processStatus.include,
        "exclude": processStatus.exclude,
        "dates": {
            "from": processStatus.dates.from,
            "to": processStatus.dates.to
        },
        "duration": {
            "start": startDate,
            "end": endDate,
            "seconds": duration
        },
        "resources": processStatus.resources
    }
}

fun setResourceEnd(resource) = do {
var startDate = ((if(!isEmpty(resource.duration.start)) resource.duration.start else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
var endDate = ((if(!isEmpty(resource.duration.end)) resource.duration.end else (now() >> "Africa/Johannesburg")) as String {format: "yyyy-MM-dd'T'HH:mm:ss"})
var duration = (endDate as DateTime as Number) - (startDate as DateTime as Number)
---
    {
        "resourceType": resource.resourceType,    
        "status":resource.status, 
        "dates": {
            "from": resource.dates.from,
            "to": resource.dates.to
        },
        "duration": {
            "start": startDate,
            "end": endDate,
            "seconds": duration
        },
        "rows": {
            "total": resource.rows.total,
            "processed": resource.rows.processed,
            "skipped": resource.rows.skipped,
            "blockSize": resource.rows.blockSize
        },
        "contained": resource.contained
    }
}

fun processComplete(processStatus) = do {
    var processStatuses = (setProcessStatus(setProcessEnd(processStatus), stsComplete)) - "status"
    ---
    {"status": stsComplete } ++ processStatuses
}

fun processStop(processStatus) = {"status": stsStopped } ++ (setProcessStatus(setProcessEnd(processStatus), stsStopped)) - "status"

fun processError(processStatus) = {"status": stsError } ++ (setProcessStatus(setProcessEnd(processStatus), stsError)) - "status"

fun resourceEndStatus(processStatus, resourceType, status) = do {
    var resource = getResource(processStatus, resourceType)
    var newResource =  {"status": status } ++ (setResourceEnd(resource) - "status")
    ---
    (processStatus - "resources") ++ {"resources": (processStatus.resources filter (r) -> r.resourceType != resourceType) << newResource}
}

fun addResource(processStatus, resourceItem) = do {
    var resource = getResource(processStatus, resourceItem.resourceType)
    ---
    (processStatus - "resources") ++ {"resources": ((processStatus.resources filter ((s) -> s.resourceType != resourceItem.resourceType)) << (if(isEmpty(resource)) resourceItem
            else combineResource(resource, resourceItem))) 
    }
}

fun isResourceActive(processStatus, resourceType) = do {
var resource = getResource(processStatus, resourceType)
---
    resource.status == stsRunning
}
fun isProcessActive(processStatus) = processStatus.status == stsRunning
fun resourceComplete(processStatus, resourceType) = resourceEndStatus(processStatus, resourceType, stsComplete)
fun resourceStop(processStatus, resourceType) = resourceEndStatus(processStatus, resourceType, stsStopped)
fun resourceError(processStatus, resourceType) = resourceEndStatus(processStatus, resourceType, stsError)

fun clearProcess() = {}
fun archiveProcess(processStatus, history) = [processStatus] ++ history
