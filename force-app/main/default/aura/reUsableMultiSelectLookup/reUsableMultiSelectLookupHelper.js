({
    searchHelper : function(component,event,getInputkeyWord) {
        debugger;
        // call the apex class method 
        let ArrayToPassApex=[];
        let TempArray=component.get("v.lstSelectedRecords");
        if(TempArray.length!=0){
            for(let i=0;i<TempArray.length;i++){
                if(TempArray[i].Id!=null){
                    ArrayToPassApex.push(TempArray[i]); 
                }
            } 
        }else{
            ArrayToPassApex=TempArray;
        }
        let Array=[];
        var action = component.get("c.fetchLookUpValues");
        // set param to method  
        action.setParams({
            'searchKeyWord': getInputkeyWord,
            'ObjectName' : component.get("v.objectAPIName"),
            'ExcludeitemsList' : ArrayToPassApex
        });
        // set a callBack    
        action.setCallback(this, function(response) {
            $A.util.removeClass(component.find("mySpinner"), "slds-show");
            var state = response.getState();
            if (state === "SUCCESS") {
                var storeResponse = response.getReturnValue();
                // if storeResponse size is equal 0 ,display No Records Found... message on screen.                }
                if (storeResponse.length == 0) {
                    component.set("v.Message", 'No Records Found...');
                    let obj={Id:null,Name:null,Email:null};
                    obj.Id=null;
                    obj.Name=getInputkeyWord;
                    obj.Email=getInputkeyWord;
                    Array.push(obj);
                    component.set("v.listOfSearchRecords", Array);
                } else {
                    component.set("v.Message", '');
                    // set searchResult list with return value from server.
                    component.set("v.listOfSearchRecords", storeResponse);
                }
                
                /*if(storeResponse.length==0){
                     component.set("v.listOfSearchRecordsNotFound", Array);
                }*/
               
            }
        });
        // enqueue the Action  
        $A.enqueueAction(action);
    },
})