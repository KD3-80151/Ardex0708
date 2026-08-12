import { LightningElement, track } from 'lwc';
import getValidSchemes from '@salesforce/apex/DmsPortal_Controller.getValidSchemes';

export default class DmsPortalSchemeDiscounts extends LightningElement {
    @track schemes;
    @track isLoading = false;

    get hasSchemes() {
        return this.schemes && this.schemes.length > 0;
    }
    connectedCallback() {
        debugger;
        this.isLoading = true;
        getValidSchemes()
        .then(result => {
            if(result){
                this.schemes = result;
                const colors = ['#e3f2fd', '#d3bbffff', '#ffd2adff', '#e6f7ec', '#ffc0ddff'];
                this.schemes = this.schemes.map((scheme, index) => {
                    const bgColor = colors[Math.floor(Math.random() * colors.length)];
                    return {
                        ...scheme,
                        randomStyle: `background-color: ${bgColor};`
                    };
                });
                this.isLoading = false;
            } else {
                this.schemes = [];
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.log(JSON.stringify(error));
            this.isLoading = false;
        })
    } 
}