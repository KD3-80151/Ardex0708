import { LightningElement, api, track } from 'lwc';
import getproductWarehouseRecords from '@salesforce/apex/TransferWarehouseProducts.getproductWarehouseRecords';
import insertWarehouseTransferLog from '@salesforce/apex/TransferWarehouseProducts.insertWarehouseTransferLog';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';

export default class WarehouseTransfer extends NavigationMixin(LightningElement) {

    @api recordId;
    @track saveDraftValues = [];
    Textval;
    rowid;
    whList = [];

    @api qtyToTransfer;
    @api currentInven;

    @track recList = [];
    @track SaveDisable = true;
    @track showErrorPopUp = true;
     @track paginatedOppRecs = [];
     @track totalFinalQuan = 0;
     @track finalQuan = 0;
     @track warehouseMaster;
     @track currentPage = 1;

    connectedCallback() {
        this.handleSearch();
    }

    @track selectedRecord = [];
    @track warehouseProductList = [];
    @track searchKey;
    @track pageLength = 5;
    @track page = 0;
    @track searchable = [];
    @api selectedwareHouseId;
     @track totalFinalQuaninTon = 0;

    handleSearch() {
        debugger;
        getproductWarehouseRecords({ recid: this.selectedwareHouseId })
            .then((result) => {
                this.recList = [];
                for (let i = 0; i < result.length; i++) {
                    let rec = { ...result[i] };
                    rec.onSelectEnable = true;
                    rec.serialNumber = i + 1;
                    rec.qtyToTransfer = '';
                    rec.currentInven = rec.Actual_Inventory__c;
                    rec.weightperUnit = rec.Product__r.Weight_per_Unit__c;
                    rec.totalQuan = 0;
                    this.recList[i] = rec;
                    
                    this.warehouseProductList[i] = rec;
                    console.log('this.data[i].url -- ', rec);
                }

                if(this.recList.length > 0){
                        setTimeout(() => {
                            const pagination = this.template.querySelector('c-custom-pagination-comp');
                            if (pagination) pagination.setPagination(5);
                        });
                    }

                for (let i = 0; i < this.pageLength; i++) {
                    this.searchable.push(this.recList[i]);
                }
            })
            .catch((error) => {
                this.error = error;
            });

    }

    @track paginatedInventories = [];

    jobPaginationCallback(event) {
        debugger;
        this.paginatedInventories = event.detail.recordToDisplay;
       this.currentPage = parseInt(event.detail.curPage); 
            this.pageLength = parseInt(event.detail.recordToDisplay.length); 

            this.paginatedInventories = event.detail.recordToDisplay.map((rec, index) => {
                const globalIndex = ((this.currentPage - 1) * this.pageLength) + (index + 1);
                return { ...rec, serialNumber: globalIndex };
            });
       
    }

    getSelectedName(event) {
        debugger;
        const selectedRows = event.detail.selectedRows;
        console.log('selectedRows', selectedRows);
        this.selectedRecord = selectedRows;
    }

    @track pushToApexFromJs = [];

    handleInputChange(event) {
        debugger;
        this.totalFinalQuan = 0;
        this.totalFinalQuaninTon = 0;
        this.finalQuan = 0;

        const currenttypedvalue = event.detail.value;  // parseInt(event.detail.value);
        const currentRecId = event.target.dataset.id;

        let index = event.target.dataset.index;

        let SelectedRecord = this.recList.find(eachProdRec => eachProdRec.Id === currentRecId);

        let tempFieldWrapperArray = [...this.recList];
        let tempData = [];

        tempFieldWrapperArray.forEach(fieldWrapper => {
           
            
            if (fieldWrapper.Id === currentRecId) {
                if (Number(currenttypedvalue) > fieldWrapper.currentInven) {
                    fieldWrapper.qtyToTransfer = 0;
                    alert('Should Not Be Greater Than Current Inventory');
                } else {
                    fieldWrapper.qtyToTransfer = Number(currenttypedvalue);
                    fieldWrapper.Current_Inventory__c = fieldWrapper.currentInven - Number(currenttypedvalue);
                    fieldWrapper.In_Transit_Inventory__c = Number(currenttypedvalue);
                    fieldWrapper.totalQuan = Number(currenttypedvalue) * (fieldWrapper.weightperUnit*0.001);
                    // fieldWrapper.Product__c = fieldWrapper.Product__c
                    fieldWrapper.checkedvalue = true;
                    fieldWrapper.weightperUnit = fieldWrapper.weightperUnit;
                   
                    
                    
                    tempData.push(fieldWrapper); // push only changed modification
                }
            }
           
             if(fieldWrapper.checkedvalue == true){
                this.totalFinalQuan += fieldWrapper.totalQuan;
                this.finalQuan += fieldWrapper.qtyToTransfer;
            }
            
        });

       this.totalFinalQuaninTon += parseFloat(this.totalFinalQuan || 0).toFixed(2) + ' (Tons)';


        if (tempData.length > 0) {
            tempData.forEach(item => {
                this.pushToApexFromJs.push({
                    pWHId: item.Id,
                    pdtId: item.Product__c,
                    Quantity: item.In_Transit_Inventory__c,
                    weightperUnit : item.weightperUnit,
                    totalQuantity : item.totalQuan

                });
            });
        }
    }


    @track selectRecord = [];
    changeHandler(event) {
        debugger;
        const recId = event.target.dataset.id;

        const index = event.currentTarget.dataset.index;
        console.log('RECiD===>', recId);
        if (event.target.checked) {
            for (let i = 0; i < this.recList.length; i++) {
                if (this.recList[i].Id == recId) {
                    this.recList[i].onSelectEnable = false;

                    if (this.selectRecord.find(record => record.Id === recId)) {
                        this.recList[i].checkedvalue = true;
                        console.log('This Record Exist');
                    }
                    else {
                        this.recList[i].checkedvalue = true;
                        this.selectRecord.push(this.recList[i])
                    }

                    if (this.selectRecord.length > 0) {
                        this.SaveDisable = false;
                    }
                }
            }
        }
        else {
            for (let i = 0; i < this.recList.length; i++) {
                if (this.recList[i].Id == recId) {
                    this.recList[i].onSelectEnable = true;
                    this.recList[i].checkedvalue = false;
                }
            }
            this.selectRecord = this.selectRecord.filter(record => record.Id !== recId);
            if (this.selectRecord.length > 0) {
                this.SaveDisable = false;
            }
            else {
                this.SaveDisable = true;
            }
        }
        console.log('selectRecord--', JSON.stringify(this.selectRecord));
    }


    ONSave() {
        debugger;
        let booleanValue = false;
        let count = 0;
        const jsonArray = this.pushToApexFromJs;

        const latestEntries = jsonArray.reduce((acc, entry) => {
            acc[entry.pWHId] = entry;
            return acc;
        }, {});

        const result = Object.values(latestEntries);

        for (let i = 0; i < result.length; i++) {
            if (this.result > 0) {
                //booleanValue=true;
                count = count + 1;

            } else {
                booleanValue = false;
            }
        }
        if (result.length == count) {
            booleanValue = true;
        }
        else {
            booleanValue = true;
        }
        console.log('result==>'+result);
        console.log('recordId--', this.recordId);
        console.log('SelectedWareHouse--', this.selectedwareHouseId);
        
        this.warehouseMaster = this.selectedwareHouseId;
        if (booleanValue == true) {
            insertWarehouseTransferLog({ prodList1: JSON.stringify(result), warehouseMasterId: this.selectedwareHouseId, SelectedWareHouseId: this.recordId,finalQuan : this.finalQuan, totalWeight : this.totalFinalQuan})
                .then((result) => {
                    debugger
                    console.log('result---->', result);
                    if (result === 'success') {


                        this.showToast();
                        this.closeModal();
                        console.log('result==>', result);
                        
    this[NavigationMixin.Navigate]({
        type: 'standard__recordPage',
        attributes: {
            recordId: this.warehouseMaster, // your Warehouse_Transfer_Log__c record Id
            objectApiName: 'Warehouse_Master__c',
            actionName: 'view'
        }
    });

                    }
                })
                .catch((error) => {
                    console.log('error===>', error);

                    // this.closeModal();
                });
        }
        else {
            window.alert('Error Provide Quantity Transfer');
        }
    }


    @track records = [];
    @track tempArray = this.searchable;
    // handleKeyChange(event) {
    //     debugger;
    //     this.searchKey = event.target.value;
    //     const searchKey = event.target.value.toLowerCase();
    //     console.log('Search Key is ' + searchKey);

    //     if (searchKey) {
    //         this.records = this.searchable;

    //         if (this.records) {
    //             let recs = [];
    //             for (let rec of this.records) {

    //                 if ((rec.Name).toLowerCase().includes(searchKey)) {
    //                     recs.push(rec);
    //                     //break;
    //                 }
    //                 console.log('Rec is ' + JSON.stringify(rec));
    //                 /*let valuesArray = Object.values( rec );
    //                 console.log( 'valuesArray is ' + valuesArray );
    //                 for ( let val of valuesArray ) {
    //                     if ( val ) {
    //                         if ( val.toLowerCase().includes( searchKey ) ) {
    //                             recs.push( rec );
    //                             break;
    //                         }
    //                     }
    //                 }*/
    //             }
    //             console.log('Recs are ' + JSON.stringify(recs));
    //             this.searchable = recs;
    //         }
    //     } else {
    //         this.searchable = this.tempArray;
    //     }

    // }

    handleKeyChange(event) {
        debugger;
        this.searchKey = event.target.value ? event.target.value.toLowerCase() : '';
        if (!this.searchKey) {
            this.paginatedInventories = this.recList.slice(0, this.pageLength);
            return;
        }
        const filtered = this.recList.filter(rec => {
            const productName = (rec.Product_Name__c || '').toLowerCase();
            return productName.includes(this.searchKey);
        });
         this.paginatedInventories = filtered.slice(0, this.pageLength);
    }



    nextpage() {
        debugger;
        let results = [];
        if (this.page <= (Math.floor(this.recList.length / this.pageLength))) {
            this.page = this.page + 1;
            for (let i = 0; i < this.pageLength; i++) {
                if ((i + (this.page * this.pageLength)) < this.recList.length) {
                    results.push(this.recList[i + (this.page * this.pageLength)]);
                }
            }
            this.searchable = results;
            console.log('searchable--', this.searchable);
        }
        // if(this.page==this.recList.length){
        //     this.disable=true;
        // }
        if (results.length == 0) {
            this.disable = true;
        }
    }

    prevpage() {
        debugger;
        let results = [];
        if (this.page >= 1) {
            this.page = this.page - 1;
            for (let i = 0; i < this.pageLength; i++) {
                if ((i + (this.page * this.pageLength)) < this.recList.length) {
                    results.push(this.recList[i + (this.page * this.pageLength)]);
                }
            }
            this.searchable = results;
            console.log('searchable--', this.searchable);
        }
        if (this.page == this.recList.length) {
            this.disable = true;
        }
    }

    showToast() {
        const event = new ShowToastEvent({
            title: 'Transfer Product Warehouse',
            message: 'Successfully Transfered',
            variant: 'success',
            mode: 'dismissable'
        });
        this.dispatchEvent(event);
    }

    closeModal() {
        debugger;
        this.dispatchEvent(new CustomEvent('close'))
    }

}