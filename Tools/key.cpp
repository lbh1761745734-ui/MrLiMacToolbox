// c++ -std=c++17 -O3 key.cpp -o key && ./key | ffmpeg -f rawvideo -pix_fmt rgba -s 152x208 -i - -start_number 0 ../Assets/Key/%02d.png
#include <cmath>
#include <cstdio>
#include <algorithm>
using namespace std;
struct V {
 double x,y,z;
 V operator+(V p) const {return {x+p.x,y+p.y,z+p.z};}
 V operator-(V p) const {return {x-p.x,y-p.y,z-p.z};}
 V operator*(double k) const{return {x*k,y*k,z*k};}
 double dot(V p){return x*p.x+y*p.y+z*p.z;}
 V unit(){return (*this)*(1./sqrt(dot(*this)));}
 V spin(double c,double s)const{return {x,c*y-s*z,s*y+c*z};}
};
double C,S;
double merge(double a,double b,double r){double h=max(r-abs(a-b),0.)/r;return min(a,b)-r*h*h*.25;}
double edge(double d,double y,double r){d+=r;y+=r;return min(max(d,y),0.)+sqrt(max(d,0.)*max(d,0.)+max(y,0.)*max(y,0.))-r;}
double shape(V p){
 V q=p.spin(C,S);
 double x=q.x+104,z=abs(q.z)-88;
 double radius=sqrt(x*x+z*z);
 double wing=merge(radius-84,edge(abs(q.x+76)-69,abs(q.z)-50,27),21);
 double plate=edge(max(wing,42-radius),abs(q.y)-14,5);
 double bead=abs(radius-74)-1.8;
 plate=min(plate,edge(bead,abs(q.y)-15.5,1.7));
 double rho=sqrt(p.y*p.y+p.z*p.z);
 double axle=edge(abs(p.x-22)-65,rho-35,9);
 double bands=edge(abs(abs(p.x-17)-41)-5,rho-38,3);
 return min(min(plate,axle),bands);
}
V normal(V p){
 V x{.45,0,0},y{0,.45,0},z{0,0,.45};
 return V{shape(p+x)-shape(p-x),shape(p+y)-shape(p-y),shape(p+z)-shape(p-z)}.unit();
}
V shade(V p,V eye){
 V n=normal(p);
 V r=n*(2*n.dot(eye))-eye;
 V q=p.spin(C,S);
 double patina=sin(q.x*1.82+sin(q.z*1.13))*sin(q.z*.91)+.33*sin(q.x*.3+q.z*.29);
 double h=r.z+0.26*r.x+.025*patina;
 double amp=.47+.36*h+.6*exp(-pow((h-.55)*6,2))+.55*exp(-pow((h+.43)*8,2));
 amp+=.07*patina+1.6*pow(max(0.,r.dot(V{-.65,-.65,.39}.unit())),24)+1.2*pow(max(0.,r.dot(V{.38,-.55,.76}.unit())),17);
 amp+=1.4*exp(-pow((h-.12)*29,2))+.53*pow(1-abs(n.dot(eye)),3);
 amp*=.52+.48*min(1.,shape(p+n*19)/19);
 amp*=1-.18*exp(-pow((p.x-52)*.25,2));
 return V{212,143,62}*amp+V{18,9,3}+V{40,84,109}*max(0.,amp-.92);
}
int main(){
 V eye=V{-.22,-1,.21}.unit(),X=V{1,-.22,0}.unit(),Y=V{.044,.2,1}.unit();
 for(int k=0;k<48;k++){
  C=cos(k*M_PI/48);S=sin(k*M_PI/48);
  for(int j=0;j<208;j++)for(int i=0;i<152;i++){
   V sum{0,0,0};int count=0;
   for(int a=0;a<2;a++)for(int b=0;b<2;b++){
    V p=X*(2*i+a+.5-216)+Y*(208-2*j-b-.5)+eye*245;
    double t=0;
    for(int it=0;it<78&&t<490;it++){
     V pt=p-eye*t; double d=shape(pt);
     if(d<.09){sum=sum+shade(pt,eye);count++;break;}
     t+=d*.92;
    }
   }
   for(double c:{sum.x,sum.y,sum.z})putchar(clamp(int(c/max(1,count)),0,255));
   putchar(count*255/4);
  }
 }
}
