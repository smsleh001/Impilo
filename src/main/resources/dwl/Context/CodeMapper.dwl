%dw 2.0
import * from dw::core::Strings
import * from dw::Runtime

fun processCodeMap (payload) = do {
	var codeMap = readUrl("classpath://resourceCodeMap.yaml","application/yaml")
	---
	substitutevalues(codeMap, payload)
}

fun getCodeMap() = do {
	var codeMap = readUrl("classpath://resourceCodeMap.yaml","application/yaml")
	---
	codeMap
}

fun substitutevalues(codeMap, payload) = do {
	var sourceSystemName = Mule::p('emr.sourceSystem')
	---
    payload mapObject (value,key) -> (key): mapValue(((codeMap[capitalize(sourceSystemName)] default [])[payload.resourceType] default []),(key),(value))

}

fun mapValue(mappings, key, value) = do {
    var keyMap = mappings[key] default []
    var hasMap = sizeOf(keyMap) > 0
    ---
    if(!hasMap)(
        value
    ) else if(((value is String) or (value is Number)) and sizeOf(mappings) == 1)(
            keyMap[value] default value
        ) else if(hasMap)(
        if(value is Object) (
            value mapObject (vo1,ko1) -> (ko1): mapValue(keyMap,ko1,vo1)
        ) else if(value is Array) (
            mapArray(keyMap, value)
        ) else (
            value
        )
    ) else (
        value
    )
}

fun mapArray(mappings, va) = do {
    va map (v) -> mapArrayElement(mappings,v)
}

fun mapArrayElement(mappings, element) = do {
    if(element is Object) (
        element mapObject (vo1,ko1) -> (ko1): mapValue(mappings,ko1,vo1)
    ) else (
        element
    )
}
