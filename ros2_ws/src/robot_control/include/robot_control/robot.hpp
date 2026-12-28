#pragma once
#include <arpa/inet.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>
#include <cerrno>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>
struct Pose { double x,y,theta; };
class Robot {
    int port_;
    std::string request(const std::string &method,const std::string &path) const {
        struct Socket { int fd; ~Socket(){if(fd>=0)::close(fd);} } sock{::socket(AF_INET,SOCK_STREAM,0)};
        if(sock.fd<0) throw std::runtime_error("socket failed");
        timeval timeout{2,0};
        ::setsockopt(sock.fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout));
        ::setsockopt(sock.fd,SOL_SOCKET,SO_SNDTIMEO,&timeout,sizeof(timeout));
        sockaddr_in addr{}; addr.sin_family=AF_INET; addr.sin_port=htons(port_);
        ::inet_pton(AF_INET,"127.0.0.1",&addr.sin_addr);
        if(::connect(sock.fd,reinterpret_cast<sockaddr*>(&addr),sizeof(addr))<0) throw std::runtime_error("Start simulator.py first");
        auto msg=method+" "+path+" HTTP/1.1\r\nHost: 127.0.0.1:"+std::to_string(port_)+"\r\nConnection: close\r\nContent-Length: 0\r\n\r\n";
        for(size_t n=0;n<msg.size();){auto k=::send(sock.fd,msg.data()+n,msg.size()-n,MSG_NOSIGNAL);if(k<0&&errno==EINTR)continue;if(k<=0)throw std::runtime_error("send failed");n+=k;}
        std::string reply;char buffer[4096];
        for(;;){auto k=::recv(sock.fd,buffer,sizeof(buffer),0);if(k<0&&errno==EINTR)continue;if(k<0)throw std::runtime_error("receive failed");if(k==0)break;reply.append(buffer,k);}
        auto sep=reply.find("\r\n\r\n");std::istringstream status(reply);std::string version;int code=0;status>>version>>code;
        if(sep==std::string::npos||code!=200)throw std::runtime_error("Simulator HTTP error: "+std::to_string(code));
        return reply.substr(sep+4);
    }
public:
    explicit Robot(int port=8765):port_(port){}
    void set_velocity(double v,double w) const {request("POST","/api/velocity?v="+std::to_string(v)+"&w="+std::to_string(w));}
    void stop() const {request("POST","/api/stop");}
    void reset(bool obstacles=true) const {request("POST",std::string("/api/reset?scene=")+(obstacles?"obstacles":"clear"));}
    void reset_scene(const std::string &scene) const {
        if(scene!="clear"&&scene!="obstacles"&&scene!="warehouse"&&scene!="indoor"&&scene!="custom") throw std::invalid_argument("invalid scene");
        request("POST","/api/reset?scene="+scene);
    }
    Pose get_pose() const {Pose p{};std::istringstream in(request("GET","/api/pose"));if(!(in>>p.x>>p.y>>p.theta))throw std::runtime_error("bad pose");return p;}
    double front_distance() const {return std::stod(request("GET","/api/front"));}
    std::vector<double> get_scan() const {std::istringstream in(request("GET","/api/scan"));std::vector<double> a;double x;while(in>>x)a.push_back(x);if(a.size()!=72)throw std::runtime_error("bad scan");return a;}
};
