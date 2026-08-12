import { LightningElement, api, track } from 'lwc';
import getFullData from '@salesforce/apex/FieldVisitTableController.getFullData';
export default class FieldVisitTable extends LightningElement {

  @track showTotalProspects=false;
  @track showExistingToBusiness=false;
  @track showNewToBusiness=false;
  @track showLostclients=false;
  @track showCases = false; 

    @api
    get category() {
        return this._category;
    }
    set category(value) {
        this._category = value;
        if(value==='Total Opportunities'){
              this.showTotalProspects=true;
              this.showExistingToBusiness=false;
              this.showNewToBusiness=false;
              this.showLostclients=false;
        }else if(value==='Converted Leads'){
              this.showTotalProspects=false;
              this.showExistingToBusiness=true;
              this.showNewToBusiness=false;
              this.showLostclients=false;
        }
        else if(value==='New Leads'){
               this.showTotalProspects=false;
              this.showExistingToBusiness=false;
              this.showNewToBusiness=true;
              this.showLostclients=false;
        }
        else if(value==='Lost Opportunities'){
              this.showTotalProspects=false;
              this.showExistingToBusiness=false;
              this.showNewToBusiness=false;
              this.showLostclients=true;
        }else if(value==='Testing Cases' || value==='Training Cases' ||value==='Sampling Cases' ||value==='Total Cases'){
            this.showTotalProspects=false;
              this.showExistingToBusiness=false;
              this.showNewToBusiness=false;
              this.showLostclients=false;
              this.showCases = true;
        }

        this.loadData();
    }
    @api   
    get searchTerm(){   
        debugger;    
        return this._searchTerm;
    }
    set searchTerm(value){
        debugger;
        this._searchTerm=value;
        this.filterDataOnSearch();
    }
    @track _searchTerm;
    @track _category;
    @track paginatedData = [];
    @track data = [];
    @track currentPage=1;
    @track tempData=[];
    @track recordsExists=this.tempData.length>0?true:false;



    // connectedCallback() {
    //         debugger;
    //         this.loadData();
            
        
    // }
   filterDataOnSearch(){
   
    if (!this.data || this.data.length === 0) {
        this.tempData = [];
        this.recordsExists=this.tempData.length>0?true:false;
        return;
    }

   if (this._searchTerm && this._searchTerm.trim() !== '') {
    const term = this._searchTerm.trim().toLowerCase();
    this.tempData = [];

    this.data.forEach(item => {
        const name = (item.Name || '').toString().trim().toLowerCase();
        if (name.indexOf(term) !== -1) { // similar to includes
            this.tempData.push(item);
        }
    });
    if(this.showCases){
         this.data.forEach(item => {
        const name = (item.CaseNumber || '').toString().trim().toLowerCase();
        if (name.indexOf(term) !== -1) { // similar to includes
            this.tempData.push(item);
        }
    });
    }
      this.recordsExists=this.tempData.length>0?true:false;
} else {
        this.tempData = this.data;
        this.recordsExists=this.tempData.length>0?true:false;

    }   
    setTimeout(() => {
     const pagination = this.template.querySelector('c-custom-pagination-comp');
      if (pagination) {
        pagination.setPagination(5);
     }
  }, 0);
}


    loadData() {
        debugger;
        console.log('category -->', this.category, ' searchTerm -->', this.searchTerm);
        getFullData({ category: this.category })
            .then(result => {
                
                this.data=result;
                if(this.showCases){
                    if(this.category =='Training Cases'){
                        this.data = this.data.filter(cs=>cs.RecordType =='On_site_Training');
                    }else if(this.category =='Sampling Cases'){
                        this.data = this.data.filter(cs=>cs.RecordType =='On_site_Sampling');
                    }else if(this.category =='Testing Cases'){
                        this.data = this.data.filter(cs=>cs.RecordType =='On_site_Testing');
                    }
                    else if(this.category =='Total Cases'){
                        this.data = result;
                    }
                }
                if(this._searchTerm==''){
                    this.tempData=this.data;
                    this.recordsExists=this.data.length>0?true:false;
                }
                this.filterDataOnSearch();

                console.log("data===========>" +result);
       
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) {
                        pagination.setPagination(5);
                    }
                }, 0);
            })
            .catch(error => {
                console.error('Error loading data:', error);
            });
    }

    jobPaginationCallback(event) {
        console.log('Pagination callback fired with data:', event.detail.recordToDisplay);
        this.paginatedData = event.detail.recordToDisplay;
        this.currentPage=event.detail.curPage;
        debugger;
        this.paginatedData=this.paginatedData.map((item,index)=>{
            return {
                ...item,
                serial:((this.currentPage-1)*5)+index+1
            }
        })
    }

}