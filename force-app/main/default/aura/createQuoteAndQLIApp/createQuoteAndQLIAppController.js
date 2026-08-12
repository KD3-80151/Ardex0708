({
	myAction : function(component, event, helper) {
		debugger;

        // alert ('from aura');
         let url = window.location.href;
        let recordId = null;

        // Example URL: https://.../lightning/r/Opportunity/006fs0000000Em9AAE/view
        let match = url.match(/\/Opportunity\/(.*?)\/view/);

        if (match && match[1]) {
            recordId = match[1];
            console.log('Opportunity Id:', recordId);
            // You can set it to an attribute if needed
            component.set("v.recordId", recordId);
        }
		var recordIdnew = component.get("v.recordId");
        console.log("Record ID:", recordIdnew);
        // alert('recordId::>>'+recordId);
        debugger;
	}
})